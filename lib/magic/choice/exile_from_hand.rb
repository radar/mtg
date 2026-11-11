module Magic
  class Choice
    # "Target opponent exiles two cards from their hand." The player picks the cards, as with a discard, but they are
    # exiled rather than put into the graveyard.
    class ExileFromHand < Discard
      def prompt
        noun = amount == 1 ? "card" : "cards"
        "Exile #{amount} #{noun} from your hand"
      end

      private

      def dispose(card) = card.exile!
    end
  end
end
