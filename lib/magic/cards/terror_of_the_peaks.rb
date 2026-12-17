module Magic
  module Cards
    TerrorOfThePeaks = Creature("Terror of the Peaks") do
      cost generic: 3, red: 2
      creature_type "Dragon"
      keywords :flying
      ward life: 3
      power 5
      toughness 4
    end

    class TerrorOfThePeaks < Creature
      class CreatureEnteredTrigger < TriggeredAbility::EnterTheBattlefield
        def should_perform?
          another_creature? && under_your_control?
        end

        # "any target" is announced as the trigger goes on the stack (603.3d).
        def target_choice = TerrorOfThePeaks::DamageChoice.new(actor: actor, creature: event.permanent)
      end

      # "that creature's power" is read on resolution (608.2h), from its last known state if it has left.
      class DamageChoice < Magic::Choice::Targeted
        def initialize(actor:, creature:)
          super(actor: actor)
          @creature = creature
        end

        def choices
          game.any_target
        end

        def choice_amount
          1
        end

        def resolve!(target:)
          deal_damage(@creature.power, to: target)
        end
      end

      def event_handlers
        super.merge(Events::EnteredTheBattlefield => CreatureEnteredTrigger)
      end
    end
  end
end
