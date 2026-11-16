module Magic
  class TriggeredAbility
    extend Forwardable
    include BattlefieldFilters
    include EffectShortcuts
    include TurnHistory
    attr_reader :event, :actor

    def_delegators :@actor, :trigger_effect

    def initialize(event:, actor:)
      @event = event
      @actor = actor
    end

    # A copy of this triggered ability (Kirol): the same trigger, resolving again for the same event. The copy keeps
    # whatever the original recorded when it triggered (see `trigger!`), so it is a duplicate, not a fresh instance.
    def copy_and_call!
      dup.call
    end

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
    #
    # This instance is the object that goes on the stack, so what it will act on is fixed here, when it triggers:
    # an ability whose effect depends on what triggered it ("search for up to that many", where "that many" counts
    # the creatures that met the trigger condition) records that in an attribute here, and `call` reads the
    # attribute instead of looking at the game again. `TriggeredAbility::Annihilator#amount` and
    # `TheEarthKing::BigAttackersTrigger#attackers` are examples.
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
