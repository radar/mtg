module Magic
  module Cards
    StormplainDetainment = Enchantment("Stormplain Detainment") do
      cost generic: 2, white: 1
    end

    class StormplainDetainment < Enchantment
      class EntersTrigger < TriggeredAbility::EnterTheBattlefield
        class TargetChoice < Magic::Choice::Targeted
          def choices
            battlefield.not_controlled_by(controller).nonland
          end

          def choice_amount = 1

          def resolve!(target:)
            actor.exile_until_leaves!(target)
          end
        end

        def target_choice = TargetChoice.new(actor: actor)
      end

      def etb_triggers = [EntersTrigger]
    end
  end
end
