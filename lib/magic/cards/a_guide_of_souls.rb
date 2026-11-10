module Magic
  module Cards
    AGuideOfSouls = Creature("A-Guide of Souls") do
      cost white: 1
      creature_type("Human Cleric")
      power 1
      toughness 2
    end

    class AGuideOfSouls < Creature
      class CreatureEntersTrigger < TriggeredAbility::EnterTheBattlefield
        def should_perform?
          another_creature? && under_your_control?
        end

        def call
          gain_life 1
          gain_energy 1
        end
      end

      class YouAttackTrigger < TriggeredAbility
        def should_perform?
          event.active_player == controller && event.attacks.any?
        end

        class PayEnergyChoice < Magic::Choice::PayEnergy
          class TargetChoice < Magic::Choice::Targeted
            def choices
              battlefield.creatures.attacking
            end

            def choice_amount = 1

            def resolve!(target:)
              add_counter "+1/+1", to: target, amount: 2
              add_counter "flying", to: target, amount: 1
              target.add_types(T::Creatures["Angel"], until_eot: false)
            end
          end

          def resolve!(**args)
            super(**args)
            choice = TargetChoice.new(actor: actor)
            game.add_choice(choice) if choice.choices.any?
          end
        end

        def call
          return if battlefield.creatures.attacking.none?
          game.choices.add(PayEnergyChoice.new(actor: actor, amount: 4)) if Magic::Choice::PayEnergy.new(actor: actor, amount: 4).can_pay?
        end
      end

      def event_handlers = super.merge({ Events::EnteredTheBattlefield => CreatureEntersTrigger, Events::FinalAttackersDeclared => YouAttackTrigger }) { |_, old, new| [*old, *new] }
    end
  end
end
