module Magic
  module Events
    # A player cycled a card (it is already in the graveyard when this fires).
    class CardCycled
      attr_reader :player, :card

      def initialize(player:, card:)
        @player = player
        @card = card
      end

      def inspect
        "#<Events::CardCycled player:#{player.name} card:#{card.name}>"
      end
    end
  end
end
