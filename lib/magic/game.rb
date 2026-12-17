module Magic
  class Game
    attr_accessor :payment_transaction
    extend Forwardable
    include LoggerlessMarshal

    attr_reader :battlefield, :exile, :stack_zone, :turns, :stack, :emblems, :current_turn, :event_listeners, :monarch,
                :play_permissions

    # Cards with a `zone_replacement_effects` of their own ("If ~ would be put into a graveyard from anywhere"),
    # registered when the card is built (`Card#initialize`), so finding replacement effects doesn't have to scan
    # every card in every zone.
    def zone_replacement_cards = (@zone_replacement_cards ||= [])

    class EmblemList
      include Enumerable

      def initialize(game)
        @game = game
        @items = []
      end

      def <<(emblem)
        @items << emblem
        @game.subscribe(emblem)
        self
      end

      def remove_owned_by(player)
        @items.delete_if do |emblem|
          next false unless emblem.owner == player
          @game.unsubscribe(emblem)
          true
        end
      end

      def each(&block)
        @items.each(&block)
      end
    end

    def_delegators :@battlefield, :creatures
    def_delegators :@stack, :choices, :add_choice, :skip_choice!, :resolve_choice!, :effects

    def_delegators :@current_turn, :take_action, :take_actions, :can_cast_sorcery?

    def self.start!(players:, starting_player: nil, shuffle: true, deck_validator: nil, **options)
      new(**options).tap do |game|
        players.each { |player| game.add_player(player) }
        game.start!(starting_player:, shuffle:, deck_validator:)
      end
    end

    def initialize(
      battlefield: Zones::Battlefield.new(owner: self),
      exile: Zones::Exile.new(owner: self),
      effects: [],
      players: [],
      stack: nil,
      logger: nil,
      queue_triggers: true,
      format: :standard,
      enforce_priority: false
    )
      @format = format
      @command_zone = Zones::Command.new(owner: self)
      @battlefield = battlefield
      @exile = exile
      @stack_zone = Zones::Stack.new(owner: self)
      @stack = Stack.new(game: self)
      @effects = effects
      @player_count = 0
      @players = []
      @emblems = EmblemList.new(self)
      @play_permissions = PlayPermissions.new(self)
      @turns = []
      @extra_turns = []
      @event_listeners = []
      @monarch = nil
      @queue_triggers = queue_triggers
      @pending_triggers = []
      @enforce_priority = enforce_priority
      @priority_player = nil
      @passed_players = []
      subscribe(self)
      add_players(*players)
    end

    attr_reader :priority_player

    def priority_passes = @passed_players.count

    # Built lazily, and not marshalled (see LoggerlessMarshal).
    def logger
      @logger ||= Logger.new(STDOUT).tap { |logger| logger.level = ENV['LOG_LEVEL'] || "INFO" }
    end

    # When true, Turn#take_action rejects actions from a player who doesn't hold priority.
    # Off by default so specs that drive several players' actions directly keep working.
    def enforce_priority?
      @enforce_priority
    end

    # Rule 117.3: +player+ receives priority and the pass count restarts.
    def grant_priority!(player)
      player ||= current_turn.turn_player
      @priority_player = player.lost? ? player_after(player) : player
      @passed_players = []
    end

    # Steps with no priority (untap, cleanup).
    def revoke_priority!
      @priority_player = nil
      @passed_players = []
    end

    def priority_reason(action)
      return unless enforce_priority?
      return "player has left the game" if action.player.lost?
      return unless action.uses_priority?
      if action.is_a?(Actions::ActivateManaAbility) && current_turn.declaration_player == action.player && current_turn.attack_payment_pending?
        return
      end
      return "a choice is pending" if stack.pending_choices?
      return if priority_player == action.player

      "#{action.player.inspect} does not have priority"
    end

    # Rule 117.3c: a player who takes an action that uses priority keeps priority afterwards,
    # and the players who had already passed must pass again.
    def priority_action_taken!(action)
      grant_priority!(action.player) if action.uses_priority? && priority_player
    end

    # Rule 117.3d: the priority player passes. When every remaining player has passed in
    # succession, the top item of the stack resolves (and the active player gets priority
    # again), or, with an empty stack, the step ends. Returns :passed, :resolved, :step_ended
    # or :choice_pending (a choice must be resolved before priority can move on).
    def pass_priority!
      return :choice_pending if stack.pending_choices?
      raise "No player has priority" unless priority_player

      @passed_players << priority_player
      if (remaining_players - @passed_players).any?
        @priority_player = player_after(priority_player)
        return :passed
      end

      if stack.empty?
        current_turn.advance_step!
        :step_ended
      else
        revoke_priority!
        @priority_after_resolution = current_turn.turn_player
        stack.resolve_top!
        :resolved
      end
    end

    # Rule 117.5: SBAs are checked and pending triggers go on the stack before a player
    # receives priority; if anything went on the stack the active player receives it.
    def receive_priority!(player)
      stack_size = stack.count
      check_state_based_actions!
      grant_priority!(stack.count > stack_size ? current_turn.active_player : player)
    end

    def queue_triggers?
      @queue_triggers
    end

    def pending_triggers
      @pending_triggers
    end

    def queue_trigger!(ability)
      ability.capture_controller! if ability.is_a?(TriggeredAbility)
      return if multiplayer? && ability.controller&.lost?
      @pending_triggers << ability
    end

    # 603.12: "When you do, <targeted effect>." The reflexive trigger goes on the stack the next time a player would
    # receive priority, and its target is chosen then. `choice` is the `Choice::Targeted` that performs the effect. Its
    # controller is the controller of the ability or spell that is resolving. A mode choice ("When you do, choose one")
    # makes a modal reflexive trigger instead. Without the trigger queue, the choice is asked at once.
    def reflexive_trigger!(choice, controller: choice.controller)
      return add_choice(choice) unless queue_triggers?

      klass = choice.is_a?(Choice::Targeted) ? TriggeredAbility::Reflexive : TriggeredAbility::ReflexiveModal
      ability = klass.new(choice:)
      ability.capture_controller!(controller)
      queue_trigger!(ability)
    end

    # A trigger lasting until end of turn that belongs to no permanent ("Until end of turn, whenever a creature you control
    # dies, ..."). See `Magic::DelayedTrigger`.
    def add_delayed_trigger(source:, event_class:, trigger_class:, until_turn_of: nil)
      DelayedTrigger.new(game: self, source: source, event_class: event_class, trigger_class: trigger_class, until_turn_of: until_turn_of).tap { subscribe(_1) }
    end

    attr_reader :command_zone, :format

    def commander? = format == :commander

    def add_players(*players)
      players.each(&method(:add_player))
    end

    def add_player(player)
      @player_count += 1
      @players << player
      player.join_game(self)
      subscribe(player)
    end

    def add_emblem(emblem)
      @emblems << emblem  # EmblemList handles subscription
    end

    def subscribe(listener)
      @event_listeners << listener
    end

    def unsubscribe(listener)
      @event_listeners.delete(listener)
    end

    # Supply a predetermined starter and shuffle: false for ordered fixtures.
    def start!(starting_player: nil, shuffle: true, deck_validator: nil)
      raise ArgumentError, "Game already started" if current_turn
      raise ArgumentError, "No players" if players.empty?

      identities = players.to_h { |player| [player, deck_validator&.validate_player!(player, format:)] }
      if commander?
        raise ArgumentError, "Each player needs a commander" if players.any? { _1.commanders.empty? }
      end

      unless starting_player
        chooser = players.sample
        starting_player = chooser.agent ? chooser.agent.choose_starting_player(self, chooser) : chooser
      end
      raise ArgumentError, "Unknown starting player" unless players.include?(starting_player)

      players.each { _1.prepare_commanders!(colors: identities[_1]) } if commander?
      @players = players.rotate(players.index(starting_player))
      @current_turn = add_turn(active_player: starting_player)
      @skip_opening_draw = players.size == 2
      players.each do |player|
        player.library.each { _1.join_game(self) }
        player.library.shuffle! if shuffle
        7.times { player.draw! }
      end
      mulligans!
      current_turn.events.clear
      offer_opening_hand_cards!
      revoke_priority!
      self
    end

    def skip_opening_draw?
      @skip_opening_draw && current_turn.number == 1 && !current_turn.in_additional_beginning_phase?
    end

    # 103.5: everyone declares before anyone redraws. A player who keeps
    # drops out of all subsequent rounds. The first multiplayer mulligan is free.
    def mulligans!
      free = players.size > 2 ? 1 : 0
      counts = Hash.new(0)
      deciding = players
      loop do
        deciding = deciding.select { |p| counts[p] < 7 + free && p.agent&.mulligan?(self, p, counts[p]) }
        break if deciding.empty?

        deciding.each do |player|
          player.hand.cards.dup.each { |card| card.move_zone!(to: player.library) }
          player.library.shuffle!
          7.times { player.draw! }
          counts[player] += 1
        end
        deciding.each do |player|
          count = counts[player] - free
          next if count.zero?

          cards = player.agent.bottom_cards(self, player, count)
          unless cards.size == count && cards.uniq.size == count && cards.all? { player.hand.include?(_1) }
            raise ArgumentError, "Choose #{count} different cards from your hand"
          end
          cards.each do |card|
            player.hand.remove(card)
            player.library.add(card, player.library.count)
          end
        end
      end
    end
    private :mulligans!

    def notify!(*events)
      current_turn.notify!(*events)
    end

    def take_additional_turn(player: current_turn.active_player)
      # Rule 500.7: newest first, including turns created in another extra turn.
      @extra_turns.push(player)
      player
    end

    def add_turn(number: @turns.size + 1, active_player: players.first)
      turn = Turn.new(number: number, game: self, active_player: active_player)
      @turns << turn
      turn
    end

    def next_turn
      players.each { _1.empty_mana_pool!(turn_ending: true) }
      # The regular turn rotation is independent of the extra turns.
      revoke_priority!
      raise "No remaining players" if remaining_players.empty?
      player = nil
      loop do
        player = @extra_turns.pop
        unless player
          next_active_player
          player = @players.first
        end
        expire_turn_effects!(player)
        break unless player.lost?
      end

      @current_turn = add_turn(active_player: player)
      logger.debug "Starting Turn #{current_turn.number} - Active Player: #{player}"

      battlefield.each(&:apply_continuous_effects!)
      current_turn
    end

    def expire_turn_effects!(player)
      battlefield.each { _1.expire_until_turn_of!(player) }
      event_listeners.delete_if { |l| l.is_a?(DelayedTrigger) && l.until_turn_of == player }
    end

    def next_active_player
      @players = @players.rotate(1)
    end

    # The number of the most recent turn (up to and including the current one) that +player+ was the active player for.
    def latest_turn_number_of(player)
      turns.select { |turn| turn.number <= current_turn.number && turn.active_player == player }.map(&:number).max
    end

    def opponents(player)
      remaining_players - [player]
    end

    # Roadmap C2b: every action +player+ could legally attempt right now (plus `nil` for
    # "pass"), as unpaid/untargeted `Action` candidates -- see `Magic::LegalActions`.
    def legal_actions(player)
      LegalActions.new(game: self, player: player).call
    end

    # Roadmap C2c: play the game to completion using each player's Agent (Player#agent).
    # See Magic::GameRunner for what it can and can't prepare on an agent's behalf.
    def run!(max_actions: 10_000)
      raise "Game#run! needs enforce_priority: true" unless enforce_priority?

      GameRunner.new(game: self, max_actions: max_actions).call
    end

    # 800.4a: leaving the game is not a move to a graveyard.
    def player_left!(player)
      return unless multiplayer?

      @passed_players.delete(player)
      if monarch == player
        successor = current_turn.active_player || player_after(player)
        successor ? make_monarch!(successor) : @monarch = nil
      end
      emblems.remove_owned_by(player)
      zone_replacement_cards.delete_if { _1.owner == player }
      [player.library, player.hand, player.graveyard, exile, stack_zone, command_zone].each do |zone|
        zone.select { _1.owner == player }.each do |card|
          zone.remove(card)
          card.zone = nil
          unsubscribe(card)
        end
      end
      leaving = battlefield.including_phased_out.select { _1.owner == player }
      leaving.each do |permanent|
        current_turn.combat.remove_from_combat(permanent)
        permanent.detach! if permanent.respond_to?(:detach!)
        battlefield.remove(permanent)
        unsubscribe(permanent)
        permanent.zone = nil
        permanent.component_cards.each { _1.zone = nil }
      end
      battlefield.including_phased_out.each { _1.end_control_by!(player) }
      pending_triggers.reject! { _1.controller == player }
      event_listeners.delete_if { |l| l.is_a?(DelayedTrigger) && l.controller == player }
      Permanent.move_together(battlefield.including_phased_out.select { _1.controller == player }, &:exile!)
      leaving.each(&:return_cards_exiled_until_leaves!)
      current_turn.combat.attacks.reject! { _1.defending_player == player }
      current_turn.declarer_left!(player)
      stack.remove_departed!(player)
      grant_priority!(player_after(player)) if priority_player == player
    end

    # Keep all seats for turn order, duration expiry and history. Other
    # objects in a continuing multiplayer game can only see surviving players.
    def multiplayer? = @player_count > 2
    def players = multiplayer? ? remaining_players : @players

    def remaining_players
      @players.reject(&:lost?)
    end

    # Rule 104.3: the game ends when at most one player is left (in a game of more than one player).
    def over?
      @players.size > 1 && remaining_players.size <= 1
    end

    # Rule 104.4a: if every remaining player loses at the same time, the game is a draw.
    # State-based actions make players lose together, so this is true after such a pass.
    def drawn?
      @players.any? && remaining_players.empty?
    end

    def winner
      remaining_players.first if over? && !drawn?
    end

    def make_monarch!(player)
      return if monarch == player

      @monarch = player
      notify!(Events::PlayerBecameMonarch.new(player: player))
    end

    def ring_emblem_for(player)
      emblems.find { |emblem| emblem.is_a?(Emblem::TheRing) && emblem.owner == player }
    end

    def the_ring_tempts!(player)
      emblem = ring_emblem_for(player)
      unless emblem
        emblem = Emblem::TheRing.new(game: self, owner: player)
        add_emblem(emblem)
      end
      emblem.gain_next_ability!

      notify!(Events::TheRingTemptsPlayer.new(player: player))

      add_choice(Choice::RingBearer.new(player: player)) if player.creatures.any?
    end

    # Rule 103.6: after the opening hands are drawn, each player in turn order may begin the game with their Leylines
    # ("If this card is in your opening hand, you may begin the game with it on the battlefield") on the battlefield.
    def offer_opening_hand_cards!
      players.reverse_each do |player|
        player.hand.cards.select(&:begins_on_battlefield?).each { |card| add_choice(Choice::BeginOnBattlefield.new(card: card)) }
        player.hand.cards.select(&:reveals_from_opening_hand?).each { |card| add_choice(Choice::RevealFromOpeningHand.new(card: card)) }
      end
    end

    # Rule 701.40: puts +card+ onto the battlefield face down as a 2/2 creature under +controller+'s control. It can be
    # turned face up for its mana cost if it's a creature card (`Actions::TurnFaceUp`).
    def manifest!(card, controller: card.owner)
      Permanent.put_onto_battlefield(game: self, card: card, from_zone: card.zone, controller: controller, face_down: true)
    end

    # `find` is a card type ("Forest"), a `Filter[...]` name (`:basic_lands`) or a lambda taking a card.
    def search_library(actor, find:, to:, tapped: false, upto: 1, reveal: false, prompt: nil)
      noun, filter = case find
      when String then [find, ->(card) { card.any_type?(find) }]
      when Symbol then [find.to_s.tr("_", " ").chomp("s"), Filter[find]]
      else [nil, find]
      end
      prompt ||= search_library_prompt(noun, to: to, tapped: tapped, upto: upto) if noun

      add_choice(Choice::SearchLibrary.new(actor: actor, filter: filter, to_zone: to, enters_tapped: tapped, upto: upto, reveal: reveal, prompt: prompt))
    end

    def search_library_prompt(noun, to:, tapped:, upto:)
      many = upto > 1
      cards = many ? "up to #{{ 2 => "two", 3 => "three" }.fetch(upto, upto)} #{noun} cards" : "a #{noun} card"
      it = many ? "They" : "It"
      outcome = case to
      when :battlefield then "#{it} #{many ? "enter" : "enters"} the battlefield#{" tapped" if tapped}."
      when :hand then "Put #{many ? "them" : "it"} into your hand."
      when :graveyard then "Put #{many ? "them" : "it"} into your graveyard."
      when :top then "Put #{many ? "them" : "it"} on top of your library."
      end
      "Search your library for #{cards}. #{outcome}"
    end

    # Rule 725.2. These triggers have no permanent source. Both the
    # controller and the damage source's controller are recorded on trigger.
    class MonarchTrigger < TriggeredAbility
      def initialize(monarch, event)
        super(actor: monarch, event: event)
        @recipient = event.source.controller if event.is_a?(Events::CombatDamageDealt)
      end

      def controller = actor
      def capture_controller! = actor

      def call
        if @recipient
          game.make_monarch!(@recipient) unless @recipient.lost?
        else
          game.add_effect(Effects::DrawCards.new(source: controller, player: controller))
        end
      end
    end

    def receive_event(event)
      return unless monarch

      case event
      when Events::CombatDamageDealt
        return unless event.target == monarch && event.source.respond_to?(:controller)
      when Events::BeginningOfEndStep
        return unless monarch == event.active_player
      else
        return
      end
      trigger = MonarchTrigger.new(monarch, event)
      queue_triggers? ? queue_trigger!(trigger) : trigger.call
    end

    # One gain per source, even when its damage is split among blockers.
    def simultaneous_damage
      previous = @lifelink_gains
      gains = @lifelink_gains = Hash.new(0)
      begin
        yield
      ensure
        @lifelink_gains = previous
      end
      gains.each { |(_, player), amount| player.gain_life(amount) }
    end

    def record_lifelink!(source, player, amount)
      return player.gain_life(amount) unless @lifelink_gains

      @lifelink_gains[[source, player]] += amount
    end

    def any_target
      battlefield.creatures + battlefield.planeswalkers + remaining_players
    end

    def add_effect(effect)
      effect = Game::ReplacementEffectResolver.new(game: self).resolve(effect)

      logger.debug "Resolving effect: #{effect}"
      effect.resolve!
    end

    def choose_replacement_effect(effect:, replacement_effects:, replacement_context: nil)
      chooser = replacement_effect_chooser_for(effect, replacement_context)
      if chooser
        chooser.choose_replacement_effect(
          effect: effect,
          replacement_context: replacement_context,
          replacement_effects: replacement_effects,
        )
      else
        replacement_effects.first
      end
    end

    def replacement_effect_sources
      @simultaneous_sources || Game::ReplacementEffectSources.new(game: self).all
    end

    # 603.10a. Decide replacements and announce departures against the
    # original battlefield. Only after every departure is known do we move
    # the objects and publish the resulting zone entries.
    def simultaneous_zone_changes
      return yield if @zone_changes

      changes = {}.compare_by_identity
      begin
        @zone_changes = changes
        result = current_turn.with_leaving_listeners { yield }
      ensure
        @zone_changes = nil
      end
      begin
        @departing = changes
        changes.each_value(&:commit_move!)
      ensure
        @departing = nil
      end
      changes.each_value(&:announce_entry!)
      result
    end

    def defer_departure?(effect)
      return false unless @zone_changes && effect.from&.battlefield? && !effect.to.battlefield?

      # A replacement can already have moved the card backing a permanent.
      unless @zone_changes.key?(effect.target)
        @zone_changes[effect.target] = effect
        effect.announce_departure!
      end
      true
    end

    def leaving_together?(object)
      (@zone_changes || @departing)&.key?(object)
    end

    def with_simultaneous_sources
      previous = @simultaneous_sources
      @simultaneous_sources = replacement_effect_sources
      yield
    ensure
      @simultaneous_sources = previous
    end

    # Rule 704.3: perform state-based actions repeatedly until none apply, then check state triggers.
    def check_state_based_actions!
      return if @checking_state_based_actions

      # Some card instructions refresh power/toughness between effects.
      # Leave creatures in play until all instructions have finished.
      if stack.resolving? || (@priority_after_resolution && stack.pending_choices?)
        Permanents::ContinuousEffects.apply_battlefield!(self)
        return
      end

      changed = false
      @checking_state_based_actions = true
      begin
        loop do
          if @trigger_batches
            break if stack.pending_choices?
            put_pending_triggers_on_stack!
            break if stack.pending_choices?
          end

          Permanents::ContinuousEffects.apply_battlefield!(self)
          # Ascend is a static ability: the blessing is gained the moment a player controls ten permanents.
          players.each(&:citys_blessing?)
          sba_changed = StateBasedActions.new(game: self).perform!
          changed ||= sba_changed || stack.pending_choices?

          break if stack.pending_choices?
          next if sba_changed

          collect_state_triggers!
          break if pending_triggers.empty?
          changed = true

          put_pending_triggers_on_stack!
          break if stack.pending_choices?
        end
      ensure
        @checking_state_based_actions = false
      end
      changed
    end
    alias_method :tick!, :check_state_based_actions!

    # Called after each action, stack resolution and choice. SBAs are only checked when a player would
    # receive priority, so they wait while a choice is still pending (resolution is not finished yet).
    def state_based_actions_checkpoint!
      return if stack.resolving? || stack.pending_choices? || @checking_state_based_actions

      if current_turn&.cleanup_waiting?
        @priority_after_resolution = nil
        return current_turn.finish_cleanup!
      end
      check_state_based_actions!
      if @priority_after_resolution && !stack.pending_choices?
        grant_priority!(@priority_after_resolution)
        @priority_after_resolution = nil
      end
    end

    # Resolves the stack (and, transitively, the trigger queue) to quiescence, for
    # callers -- mainly specs, and raw engine calls made outside Turn#take_action --
    # that skip the normal checkpoints and want "let everything that's already queued
    # fully resolve" without simulating real priority passes. Stops at a pending choice.
    def settle!
      return if stack.resolving?

      loop do
        check_state_based_actions!
        break if stack.pending_choices?
        break if stack.empty?
        stack.resolve!
      end
    end

    # Rule 603.8
    def check_for_state_triggered_abilities
      check_state_based_actions!
    end

    def collect_state_triggers!
      abilities = battlefield.flat_map(&:state_triggered_abilities).select(&:condition_met?)
      # Sub rule: A state-triggered ability doesn't trigger again until the ability has resolved, has been countered, or has otherwise left the stack.
      abilities.each do |ability|
        queue_trigger!(ability) unless stack.include?(ability) || pending_triggers.include?(ability)
      end
    end

    def placing_triggers? = !!@trigger_batches

    # 603.3d: choose targets during placement, before anyone can respond.
    def place_trigger!(ability)
      pending_triggers.delete(ability)
      return if multiplayer? && ability.controller.lost?
      if ability.is_a?(TriggeredAbility::Modal) && !ability.mode_chosen?
        mode_choice = Choice::TriggerMode.new(ability:, choice: ability.mode_choice)
        # 700.2a: with no mode that can be chosen, the trigger is removed.
        return if mode_choice.modes&.empty?

        return add_choice(mode_choice)
      end

      choice = ability.target_choice if ability.respond_to?(:target_choice)
      return stack.add(ability) unless choice

      choice.trigger_controller = ability.controller

      if choice.choices.empty?
        ability.choose_target!(choice, nil) if choice.target_choices.min.zero?
      else
        add_choice(Choice::TriggerTarget.new(ability: ability, choice: choice))
      end
    end

    def graveyard_cards
      CardList.new(players.flat_map { _1.graveyard.items })
    end

    private

    # The next player in turn order (skipping players who have lost).
    def player_after(player)
      @players.rotate((@players.index(player) || -1) + 1).find { !_1.lost? }
    end

    # Keep the original turn seat as the anchor even if that player left.
    def turn_order
      @players.rotate(@players.index(current_turn.turn_player) || 0).reject(&:lost?)
    end
    public :player_after, :turn_order

    # Freeze the two APNAP passes (603.3b). Triggers caused by choosing
    # targets belong to the next batch, after another state-based check.
    def put_pending_triggers_on_stack!
      unless @trigger_batches
        order = turn_order
        pending_triggers.reject! { |ability| !order.include?(ability.controller) }
        second, first = pending_triggers.partition { _1.respond_to?(:triggered_by_trigger?) && _1.triggered_by_trigger? }
        @trigger_batches = [first, second].flat_map do |pass|
          order.map { |player| [player, pass.select { _1.controller == player }] }
        end
      end

      while (batch = @trigger_batches.first)
        player, triggers = batch
        waiting = triggers & pending_triggers
        if waiting.empty?
          @trigger_batches.shift
        elsif waiting.one? || (!enforce_priority? && !player.agent)
          place_trigger!(waiting.first)
        else
          add_choice(Choice::OrderTriggers.new(player: player, triggers: waiting))
        end
        return if stack.pending_choices?
      end
      @trigger_batches = nil
    end

    def replacement_effect_chooser_for(effect, replacement_context = nil)
      if replacement_context&.affected_controller
        return replacement_context.affected_controller
      end

      if effect.respond_to?(:target)
        target = effect.target
        return target if target.respond_to?(:player?) && target.player?
        return target.controller if target.respond_to?(:controller)
      end

      if effect.respond_to?(:controller)
        return effect.controller
      end

      if effect.respond_to?(:permanent) && effect.permanent.respond_to?(:controller)
        return effect.permanent.controller
      end

      nil
    end
  end
end
