module Magic
  module Cards
    GraspOfFate = Enchantment("Grasp of Fate") do
      cost generic: 1, white: 2
    end

    class GraspOfFate < Enchantment
      class Choice < Magic::Choice::Targeted
        def prompt = "Exile up to one target nonland permanent per opponent."
        def choices = game.opponents(controller).flat_map { _1.permanents.nonland.to_a }
        def multiple_targets? = true
        def choice_amount = 0..game.opponents(controller).size

        def targets_legal?(targets)
          targets.map(&:controller).uniq.size == targets.size
        end

        def resolve!(targets:)
          actor.exile_group_until_leaves!(targets)
        end
      end

      class EntersTrigger < TriggeredAbility::EnterTheBattlefield
        def target_choice = GraspOfFate::Choice.new(actor: actor)
      end

      def etb_triggers = [EntersTrigger]
    end
  end
end
