module Magic
  module Cards
    BurrogBefuddler = Creature("Burrog Befuddler") do
      cost generic: 1, blue: 1
      creature_type("Frog Wizard")
      keywords :flash
      power 2
      toughness 1
    end

    class BurrogBefuddler < Creature
      class EntersTrigger < TriggeredAbility::EnterTheBattlefield
        class TargetChoice < Magic::Choice::Targeted
          def choices
            battlefield.not_controlled_by(controller).creatures
          end

          def choice_amount = 1

          def resolve!(target:)
            pump(target, -1, 0)
          end
        end

        def target_choice = TargetChoice.new(actor: actor)
      end

      def etb_triggers = [EntersTrigger]
    end
  end
end
