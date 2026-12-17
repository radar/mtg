module Magic
  module Cards
    BojukaBog = Card("Bojuka Bog") do
      type "Land"
      enters_tapped
    end

    class BojukaBog < Card
      class EntersTrigger < TriggeredAbility::EnterTheBattlefield
        def target_choice = BojukaBog::Choice.new(actor: actor)
      end

      def etb_triggers = [EntersTrigger]

      class Choice < Magic::Choice::Targeted
        def choices = game.players
        def choice_amount = 1

        def prompt = "Exile all cards from target player's graveyard."

        def resolve!(target:)
          target.graveyard.cards.to_a.dup.each(&:exile!)
        end
      end

      class ManaAbility < Magic::TapManaAbility
        choices :black
      end

      def activated_abilities = [ManaAbility]
    end
  end
end
