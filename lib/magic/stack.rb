module Magic
  class Stack
    extend Forwardable

    def_delegators :@stack, :first, :select, :count, :include?, :map, :empty?

    attr_reader :effects, :choices, :game

    # Optional. Told about everything that goes on the stack or into the choice queue (`added(item)`), and wrapped around
    # whatever resolves them (`resolving(item) { ... }`, which must yield), so a listener can tell which item an event
    # happened under. arena's EventLog uses this to show what caused what.
    attr_accessor :observer

    class TargetedCast
      class InvalidTarget < StandardError; end

      attr_reader :card

      def initialize(card, targets:)
        @card = card
        @targets = targets
      end

      def name
        card.name
      end

      def validate!
        raise InvalidTarget if @targets.any? { |target| !card.target_choices.include?(target) }
      end

      def resolve!
        card.resolve!(target: @targets.first)
      end
    end

    include LoggerlessMarshal

    # Shares the game's logger when there is one; not marshalled (see LoggerlessMarshal).
    def logger
      @logger ||= @game&.logger || Logger.new($stdout)
    end

    def initialize(logger: nil, stack: [], effects: [], choices: [], game: nil)
      @logger = logger
      @game = game
      @stack = stack
      @effects = Effects.new(effects)
      @choices = Choices.new(choices).tap { |list| list.stack = self }
    end

    def add(item)
      logger.debug "Item added to stack: #{item}"
      @stack.unshift(item)
      observer&.added(item)
    end

    def remove_departed!(player)
      had_choices = pending_choices?
      @stack.delete_if do |item|
        if item.is_a?(Actions::Cast) && item.card.owner == player
          true
        elsif (item.respond_to?(:controller) ? item.controller : item.respond_to?(:player) && item.player) == player
          item.exile! if item.is_a?(Actions::Cast)
          true
        end
      end
      if @pending_spell && [@pending_spell.card.owner, @pending_spell.player].include?(player)
        spell = @pending_spell
        @pending_spell = nil
        spell.exile! unless spell.card.owner == player
        choices.delete_if { _1.actor.equal?(spell.card) }
      end
      choices.to_a.dup.each do |choice|
        if choice.is_a?(Choice::TriggerTarget) && choice.chooser != player
          choices.delete(choice) if choice.choices.empty? && choice.target_choices.min.positive?
          next
        end
        next unless choice.chooser == player || (choice.actor.respond_to?(:controller) && choice.actor.controller == player)
        index = choices.index(choice)
        next unless index

        choices.delete_at(index)
        replacement = departure_choice(choice, player)
        choices.insert(index, replacement) if replacement
      end
      finish_choice!(nil) if had_choices && !resolving? && !pending_choices?
    end

    def departure_choice(choice, player)
      if choice.is_a?(Choice::SimultaneousSacrifice) && choice.chooser == player
        during_resolution { choice.advance! }
        return
      end
      if choice.chooser == player && choice.respond_to?(:chooser_departed!) && !choice.actor.controller.lost?
        during_resolution { choice.chooser_departed! }
        return
      end
      return if choice.requires_original_player?
      return if choice.actor.respond_to?(:controller) && choice.actor.controller&.lost?
      if choice.payment_choice?
        during_resolution { choice.decline! if choice.respond_to?(:decline!) }
        return
      end
      # 800.4a, 800.4g: a decision among the departed player's own cards and permanents ("sacrifice a creature",
      # "discard a card") has nothing left to choose from once those objects leave with them, so nobody makes it.
      return if choice.chooser == player && departed_options?(choice)
      if choice.rule_choice?
        successor = game.player_after(player)
        return successor && choice.assign_decision_to(successor)
      end

      controller = choice.actor.controller
      opponents = game.opponents(controller)
      return choice.assign_decision_to(opponents.first || controller) if opponents.size <= 1

      Choice::ReplacementChooser.new(original: choice, chooser: controller)
    end

    def departed_options?(choice)
      return false unless choice.respond_to?(:choices)

      options = choice.choices
      options.respond_to?(:empty?) && options.empty?
    end

    def remove(target)
      @stack.delete(target)
    end

    # Exiles every spell on the stack and removes every ability ("End the turn", rule 723.1b).
    def exile!
      @stack.each { _1.exile! if _1.respond_to?(:exile!) }
      @stack.clear
    end

    def counter!(target)
      remove(target)
      target.countered!
    end

    def spells
      @stack.select { |item| item.is_a?(Actions::Cast) || (item.is_a?(SpellCopy) && item.spell?) }
    end

    # Split second (rule 702.61): players can't cast spells or activate non-mana abilities meanwhile.
    def split_second?
      spells.any? { |spell| spell.card.keywords.include?(Cards::Keywords::SPLIT_SECOND) }
    end

    def abilities
      @stack.select { |item| item.is_a?(Actions::Activation) || item.is_a?(TriggeredAbility) || (item.is_a?(SpellCopy) && !item.spell?) }
    end

    def cards
      @stack.map do |item|
        item.respond_to?(:card) ? item.card : item
      end
    end

    def add_choice(choice)
      logger.debug "Choice added: #{choice}"
      choice = @choices.add(choice)

      if choice.is_a?(Magic::Choice::Targeted)
        # An "up to one" target (a minimum of 0) may be left unchosen, so it's not automatic.
        if choice.single_target? && choice.single_choice? && choice.target_choices.min.positive?
          logger.debug "  Only one valid target for choice, resolving choice immediately."
          resolve_choice!(target: choice.target_choices.first)
        end
      end
    end

    def pending_choices?
      @choices.any?
    end

    def resolve!
      logger.debug "Resolving stack."
      resolve_stack!
      resolve_effects!
    end

    # Resolves the whole stack (spec-friendly "everyone passes until it is empty").
    def resolve_stack!
      nil while resolve_top!
    end

    # Rule 608: resolves only the top item, then its effects, then SBAs/triggers.
    # Returns true if an item was resolved, false if the stack was empty or a
    # choice is pending.
    def resolve_top!
      return false if resolving? || @stack.empty?
      if pending_choices?
        logger.debug "Pending choices, pausing stack resolution."
        return false
      end

      item = @stack.shift
      logger.debug "Resolving #{item.name}"
      during_resolution do
        observing(item) { item.resolve! }
        resolve_effects!
      end
      game&.state_based_actions_checkpoint!
      true
    end

    # Retain the cast rather than a closure so a suspended game can be saved.
    def defer_spell_exit!(spell)
      raise "Another spell is resolving" if @pending_spell
      @pending_spell = spell
    end

    def resolving?
      @resolution_depth.to_i.positive?
    end

    def unresolved_effects
      effects.reject { _1.resolved? }
    end

    def resolve_effects!
      resolvable_effects_with_targets = effects.unresolved.targeted
      resolvable_effects_with_targets.each do |effect|
        effects.delete(effect)
        effect.targets.each do |target|
          effect.resolve(target)
        end
      end
    end

    def skip_choice!
      logger.debug "Skipping Choice: #{@choices.first}"
      choice = choices.first
      # In the automatic-pass harness a skipped mandatory target defaults
      # to the first legal answer. With priority enabled the player must choose.
      if choice.is_a?(Choice::TriggerTarget) && choice.target_choices.min.positive? && !game.enforce_priority?
        if choice.target_choices.min > 1
          return resolve_choice!(targets: choice.target_choices.min.times.map { choice.choices_for(_1).first })
        end
        return resolve_choice!(target: choice.choices.first)
      end
      if (game&.current_turn&.cleanup_waiting? && choice.is_a?(Choice::Discard)) ||
          choice.is_a?(Choice::ReplacementChooser) || choice.is_a?(Choice::OrderTriggers) || choice.is_a?(Choice::LegendRule) ||
          (choice.is_a?(Choice::TriggerTarget) && choice.target_choices.min.positive?)
        raise ArgumentError, "This choice is required"
      end
      choices.shift
      during_resolution { observing(choice) { choice.decline! if choice.respond_to?(:decline!) } }
      finish_choice!(choice)
    end

    # A triggered ability's target is chosen here: announce it like a cast or activation does.
    def announce_targets(choice, args)
      return unless game && choice.is_a?(Magic::Choice::Targeted) && choice.targets? && choice.actor.respond_to?(:controller)

      Array(args[:targets] || args[:target]).uniq.each do |target|
        next unless target.is_a?(Magic::Permanent)

        game.notify!(Events::BecameTarget.new(permanent: target, controller: choice.controller, source: choice.actor))
      end
    end
    private :announce_targets

    def resolve_choice!(**args)
      choice = choices.shift
      begin
        during_resolution do
          announce_targets(choice, args) unless choice.is_a?(Choice::TriggerTarget)
          observing(choice) { choice.resolve!(**args) }
          announce_targets(choice, args) if choice.is_a?(Choice::TriggerTarget)
        end
      rescue ArgumentError
        # An answer the choice refuses (too many cards, two lands that don't share a type) leaves it to be answered again.
        choices.unshift(choice)
        raise
      end
      finish_choice!(choice)
    end

    private

    def finish_choice!(choice)
      if !resolving? && !pending_choices? && @pending_spell
        spell = @pending_spell
        @pending_spell = nil
        during_resolution { spell.finish_resolution! }
      end
      game&.state_based_actions_checkpoint!
      return unless (choice.is_a?(Choice::TriggerTarget) || choice.is_a?(Choice::TriggerMode)) && !game.enforce_priority?
      return if resolving? || game.placing_triggers?

      # The automatic-pass path resumes after the target answer.
      resolve_top! if first == choice.ability
    end

    # An automatic choice can be nested inside another choice or an item.
    # Only the outermost return is a potential priority boundary (704.4).
    def during_resolution
      @resolution_depth = @resolution_depth.to_i + 1
      yield
    ensure
      @resolution_depth -= 1
    end

    def observing(item, &block)
      observer ? observer.resolving(item, &block) : yield
    end
  end
end
