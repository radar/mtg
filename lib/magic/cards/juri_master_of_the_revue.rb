module Magic
  module Cards
    JuriMasterOfTheRevue = Creature("Juri, Master of the Revue") do
      legendary_creature_type "Human Shaman"
      cost black: 1, red: 1
      power 1
      toughness 1
    end

    class JuriMasterOfTheRevue < Creature
      class SacrificeTrigger < TriggeredAbility
        def should_perform? = event.permanent.controller == controller

        def call
          actor.add_counter("+1/+1") if actor.zone&.battlefield?
        end
      end

      class DeathTrigger < TriggeredAbility
        def should_perform?
          event.permanent == actor
        end

        def target_choice = DamageChoice.new(actor: actor, amount: actor.power)
      end

      class DamageChoice < Magic::Choice::Targeted
        attr_reader :amount

        def prompt = "Juri deals damage equal to its power to any target."

        def initialize(amount:, **args)
          @amount = amount
          super(**args)
        end

        def choice_amount = 1

        def choices
          game.any_target
        end

        def resolve!(target:)
          actor.deal_damage(amount, to: target)
        end
      end

      def event_handlers
        {
          Events::PermanentSacrificed => SacrificeTrigger,
          Events::CreatureDied => DeathTrigger,
        }
      end
    end
  end
end