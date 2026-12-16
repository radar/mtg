module Magic
  module Cards
    IceridgeSerpent = Creature("Iceridge Serpent") do
      cost generic: 4, blue: 1
      creature_type("Serpent")
      power 3
      toughness 3
    end

    class IceridgeSerpent < Creature
      class EntersTrigger < TriggeredAbility::EnterTheBattlefield
        class TargetChoice < Magic::Choice::Targeted
          def choices
            battlefield.not_controlled_by(controller).creatures
          end

          def choice_amount = 1

          def resolve!(target:)
            bounce(target)
          end
        end

        def target_choice = TargetChoice.new(actor: actor)
      end

      def etb_triggers = [EntersTrigger]
    end
  end
end
