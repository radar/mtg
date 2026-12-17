module Magic
  module Cards
    KitesailFreebooter = Creature("Kitesail Freebooter") do
      cost generic: 1, black: 1
      creature_type "Human Pirate"
      keywords :flying
      power 1
      toughness 2
    end

    class KitesailFreebooter < Creature
      # "You choose a noncreature, nonland card from it. Exile that card until this creature leaves the battlefield."
      # Taking none (no legal card) is `game.skip_choice!`. The opponent's hand is revealed first.
      class ExileChoice < Magic::Choice::Targeted
        attr_reader :opponent

        def initialize(actor:, opponent:)
          @opponent = opponent
          super(actor:)
        end

        def choices = opponent.hand.cards.reject { |card| card.creature? || card.land? }
        def choice_amount = 1

        # A choice from the revealed hand, not a target.
        def targets? = false

        def resolve!(target:)
          actor.exile_card_from_hand_until_leaves!(target)
        end
      end

      # "When this creature enters, target opponent reveals their hand." The opponent is chosen as the trigger is put
      # on the stack (603.3d); in a multiplayer game only that opponent reveals.
      class OpponentChoice < Magic::Choice::Targeted
        def choices = game.opponents(controller)
        def choice_amount = 1

        def resolve!(target:)
          reveal_cards(target.hand.cards) if target.hand.any?
          choice = ExileChoice.new(actor:, opponent: target)
          game.add_choice(choice) if choice.choices.any?
        end
      end

      class EntersTrigger < TriggeredAbility::EnterTheBattlefield
        def target_choice = OpponentChoice.new(actor:)
      end

      # The exiled card returns to its owner's hand as this creature leaves (`Permanent#return_cards_exiled_until_leaves!`).
      def etb_triggers = [EntersTrigger]
    end
  end
end
