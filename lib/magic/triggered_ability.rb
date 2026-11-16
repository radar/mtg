module Magic
  class TriggeredAbility
    extend Forwardable
    include BattlefieldFilters
    include EffectShortcuts
    include TurnHistory
    attr_reader :event, :actor

    def_delegators :@actor, :trigger_effect

    # Captures every `trigger_time_value` once `trigger!` says the ability triggers. Prepended to each subclass (see
    # `inherited`), so it wraps a subclass's own `trigger!` override too; capturing is idempotent.
    module CapturesTriggerTimeValues
      def trigger!
        super.tap { |triggered| capture_trigger_time_values! if triggered }
      end
    end

    def self.inherited(subclass)
      super
      subclass.prepend(CapturesTriggerTimeValues)
    end

    # A value fixed when the ability triggers, not when it resolves ("search for up to that many", "X is the number
    # of attacking creatures with power 4 or greater"). The block runs in the ability's scope the first time the
    # value is read or when the ability triggers, whichever comes first; later reads (in `call`) return that value
    # even if the game state has changed in between.
    #
    #   trigger_time_value(:big_attackers) { event.attacks.map(&:attacker).select { _1.power >= 4 } }
    def self.trigger_time_value(name, &block)
      own_trigger_time_values << name
      define_method(name) do
        @trigger_time_values ||= {}
        return @trigger_time_values[name] if @trigger_time_values.key?(name)

        @trigger_time_values[name] = instance_exec(&block)
      end
    end

    def self.own_trigger_time_values = (@own_trigger_time_values ||= [])

    def self.trigger_time_value_names
      ancestors.grep(Class).select { _1 <= TriggeredAbility }.flat_map(&:own_trigger_time_values).uniq
    end

    def initialize(event:, actor:)
      @event = event
      @actor = actor
    end

    def capture_trigger_time_values!
      self.class.trigger_time_value_names.each { public_send(_1) }
    end

    # A copy of this triggered ability (Kirol): the same trigger, resolving again for the same event, with the same
    # trigger-time values.
    def copy_and_call!
      copy = self.class.new(event:, actor:)
      copy.trigger_time_values = @trigger_time_values&.dup
      copy.call
    end

    protected

    attr_writer :trigger_time_values

    public

    def you?
      controller == event.player
    end

    def controllers_turn?
      game.current_turn.active_player == controller
    end

    # "that player" in a trigger's effect: the player the event is about (who cast, drew or
    # started a step), the player who was dealt damage, or the controller of the creature that
    # entered ("Whenever a creature an opponent controls enters, that player loses 1 life").
    def that_player
      if event.respond_to?(:player) then event.player
      elsif event.respond_to?(:target) then event.target
      else event.permanent.controller
      end
    end

    def life_gained_by(controller)
      game.current_turn.life_gained_by_player(controller)
    end

    def opponent?
      !you?
    end

    def opponents
      game.opponents(controller)
    end

    # "<Do this> if an opponent controls more lands than you" (Beza, the Bounding Spring): runs the block when
    # `controller.behind_an_opponent_in?(stat)`.
    def if_an_opponent_has_more(stat, &block)
      instance_exec(&block) if controller.behind_an_opponent_in?(stat)
    end

    def this?
      actor == event.permanent
    end

    def type?(type)
      event.permanent.type?(type)
    end

    def creature?
      event.permanent.creature?
    end

    def creature_under_your_control?
      you? && creature?
    end

    def under_your_control?
      event.permanent.controller?(controller)
    end

    # The following assume the event carries a spell as event.source (e.g.
    # Events::DamageDealt) rather than event.permanent.
    def instant?
      event.source.instant?
    end

    def sorcery?
      event.source.sorcery?
    end

    def single_target_spell?
      !(event.source.respond_to?(:multi_target?) && event.source.multi_target?)
    end

    def spell_controlled_by_you?
      event.source.controller == controller
    end

    def damage_target_creature?
      event.target.is_a?(Permanent) && event.target.creature?
    end

    # A trigger's counters go on its own permanent unless it says `to:`.
    def add_counter(counter_type, to: actor, amount: 1, **args)
      super
    end

    def should_perform?
      true
    end

    def hand
      controller.hand
    end

    def call
      raise NotImplementedError, "#{self.class} must implement #call"
    end

    # Whether this ability triggers right now: `should_perform?` plus any
    # trigger-time bookkeeping (e.g. TriggeredAbility::OncePerTurn's marking). Split
    # out from `perform!` so Permanent#perform_trigger! can decide *that* an ability
    # triggers, and do any such bookkeeping, without executing its effect immediately
    # (see Game#queue_triggers?) -- the effect itself is `call`, invoked later via
    # `resolve!` once queued, or immediately below via `perform!` when not queuing.
    def trigger!
      should_perform?
    end

    def perform!
      return unless trigger!
      call
    end

    # Lets a queued instance sit on Stack like Actions::Cast/ActivateAbility do
    # (see Game#queue_triggers?/#put_pending_triggers_on_stack!).
    def name
      self.class.name
    end

    def resolve!
      call
    end

    # Countered on the stack (Consign to Memory, Sublime Epiphany): already removed from the stack, so only announce it.
    def countered!
      game.notify!(Events::AbilityCountered.new(ability: self, player: controller))
    end
  end
end
