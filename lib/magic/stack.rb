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
      @stack.delete_if do |item|
        if item.is_a?(Actions::Cast) && item.card.owner == player
          true
        elsif (item.respond_to?(:controller) ? item.controller : item.respond_to?(:player) && item.player) == player
          item.exile! if item.is_a?(Actions::Cast)
          true
        end
      end
      choices.delete_if { _1.chooser == player }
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
      @stack.select { |item| item.is_a?(Magic::Actions::Cast) }
    end

    # Split second (rule 702.61): players can't cast spells or activate non-mana abilities meanwhile.
    def split_second?
      spells.any? { |spell| spell.card.keywords.include?(Cards::Keywords::SPLIT_SECOND) }
    end

    def abilities
      @stack.select { |item| item.is_a?(Magic::Actions::ActivateAbility) || item.is_a?(TriggeredAbility) }
    end

    def cards
      @stack.map do |item|
        item.respond_to?(:card) ? item.card : item
      end
    end

    def add_choice(choice)
      logger.debug "Choice added: #{choice}"
      @choices.add(choice)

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
        return resolve_choice!(target: choice.choices.first)
      end
      if (game&.current_turn&.cleanup_waiting? && choice.is_a?(Choice::Discard)) ||
          choice.is_a?(Choice::OrderTriggers) || choice.is_a?(Choice::LegendRule) ||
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

      Array(args[:target]).each do |target|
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
      game&.state_based_actions_checkpoint!
      return unless choice.is_a?(Choice::TriggerTarget) && !game.enforce_priority?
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
