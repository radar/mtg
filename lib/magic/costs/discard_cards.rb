module Magic
  module Costs
    class DiscardCards
      attr_reader :player, :count

      def initialize(player, count)
        @player = player
        @count = count
      end

      # Takes the player like every other cost; the discarder is fixed.
      def can_pay?(_player = nil)
        player.hand.count >= count
      end

      def question(_player, id: :cost)
        Questions::PickMany.new(id:, prompt: "Choose #{count} cards to discard", options: player.hand.to_a, min: count)
      end

      def pay_answer(_player, answer) = pay(payment: answer)

      def pay(payment:)
        raise "Must discard #{count} cards" unless payment.size == count

        payment.each { |card| player.hand.discard(card) }
      end

      def finalize!(_player)
      end
    end
  end
end
