module Magic
  module Cards
    ThoughtStalkerWarlock = Creature("Thought-Stalker Warlock") do
      cost generic: 2, black: 1
      creature_type("Lizard Warlock")
      keywords :menace
      power 2
      toughness 2
    end

    class ThoughtStalkerWarlock < Creature
      # When this creature enters, choose target opponent. If they lost life this turn, they reveal their hand,
      # you choose a nonland card from it, and they discard that card. Otherwise, they discard a card.
      class EntersTrigger < TriggeredAbility::EnterTheBattlefield
        def target_choice = OpponentChoice.new(actor:)
      end

      class OpponentChoice < Magic::Choice::TargetOpponent
        def resolve!(target:)
          return if target.hand.none?

          if game.current_turn.life_lost_by_player(target).positive?
            reveal_cards(target.hand.cards.to_a)
            choice = Magic::Choice::DiscardFromRevealedHand.new(actor:, player: target, excluded_types: ["Land"])
            game.choices.add(choice) if choice.choices.any?
          else
            game.choices.add(Magic::Choice::Discard.new(actor:, player: target))
          end
        end
      end

      def etb_triggers = [EntersTrigger]
    end
  end
end
