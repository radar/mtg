module Magic
  module Cards
    BattleRattleShaman = Creature("Battle-Rattle Shaman") do
      cost generic: 3, red: 1
      creature_type "Goblin Shaman"
      power 2
      toughness 2
    end

    class BattleRattleShaman < Creature
      # "You may have target creature get +2/+0 until end of turn." The target is chosen as the trigger goes on the
      # stack (603.3d). Whether to pump it is decided on resolution: `resolve_choice!` to pump, `skip_choice!` not to.
      class PumpChoice < Magic::Choice::Targeted
        def choices = battlefield.creatures
        def choice_amount = 1

        def resolve!(target:)
          game.add_choice(MayPump.new(actor:, target:))
        end
      end

      class MayPump < Magic::Choice::May
        def initialize(actor:, target:)
          super(actor:)
          @target = target
        end

        def prompt = "Have #{@target.name} get +2/+0 until end of turn?"

        def resolve!
          pump(@target, 2, 0)
        end
      end

      # "At the beginning of combat on your turn, ..."
      class BeginningOfCombatTrigger < TriggeredAbility
        def should_perform? = event.active_player == controller

        def target_choice = PumpChoice.new(actor:)
      end

      def event_handlers = { Events::BeginningOfCombat => BeginningOfCombatTrigger }
    end
  end
end
