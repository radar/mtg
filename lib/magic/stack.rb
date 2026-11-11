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
      return false if @stack.empty?
      if pending_choices?
        logger.debug "Pending choices, pausing stack resolution."
        return false
      end

      item = @stack.shift
      logger.debug "Resolving #{item.name}"
      observing(item) { item.resolve! }

      resolve_effects!
      game&.state_based_actions_checkpoint!
      true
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
      choice = choices.shift
      observing(choice) { choice.decline! if choice.respond_to?(:decline!) }
    end

    # A triggered ability's target is chosen here: announce it like a cast or activation does.
    def announce_targets(choice, args)
      return unless game && choice.is_a?(Magic::Choice::Targeted) && choice.actor.respond_to?(:controller)

      Array(args[:target]).each do |target|
        next unless target.is_a?(Magic::Permanent)

        game.notify!(Events::BecameTarget.new(permanent: target, controller: choice.actor.controller, source: choice.actor))
      end
    end
    private :announce_targets

    def resolve_choice!(**args)
      choice = choices.shift
      announce_targets(choice, args)
      begin
        observing(choice) { choice.resolve!(**args) }
      rescue ArgumentError
        # An answer the choice refuses (too many cards, two lands that don't share a type) leaves it to be answered again.
        choices.unshift(choice)
        raise
      end
      game&.state_based_actions_checkpoint!
    end

    private

    def observing(item, &block)
      observer ? observer.resolving(item, &block) : yield
    end
  end
end
