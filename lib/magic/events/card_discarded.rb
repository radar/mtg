module Magic
  module Events
    # A player discarded `card` (`Card#discard!`), for "Whenever an opponent discards a card" (Tinybones, Bauble
    # Burglar). `card` is where the discard put it: usually the graveyard, or exile for madness.
    class CardDiscarded
      attr_reader :card, :player

      def initialize(card:, player:)
        @card = card
        @player = player
      end

      def inspect
        "#<Events::CardDiscarded card: #{card.name}, player: #{player.name}>"
      end
    end
  end
end
