module Magic
  module Costs
    class Discard
      attr_reader :player, :predicate
      def initialize(player, predicate = nil)
        @player = player
        @predicate = predicate || -> (c) { true }
      end

      # Takes the player like every other cost; the discarder is fixed.
      def can_pay?(_player = nil)
        valid_targets.any?
      end

      def question(_player, id: :cost)
        Questions::PickOne.new(id:, prompt: "Choose a card to discard", options: valid_targets.to_a)
      end

      def pay_answer(_player, answer) = pay(player:, payment: answer)

      def pay(player:, payment:)
        raise "Invalid target chosen for discard" unless valid_targets.include?(payment)
        player.hand.discard(payment)
      end

      def finalize!(_player)
      end

      def valid_targets
        player.hand.select(&predicate)
      end
    end
  end
end
