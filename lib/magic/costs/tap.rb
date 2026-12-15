module Magic
  module Costs
    # "Tap an untapped permanent you control" (not the {T} symbol: that's Costs::SelfTap). The payer names the
    # permanent.
    class Tap
      def pay(permanent)
        permanent.tap!
      end

      def candidates(player) = player.permanents.select(&:untapped?)

      def can_pay?(player)
        candidates(player).any?
      end

      def question(player, id: :cost)
        Questions::PickOne.new(id:, prompt: "Choose a permanent to tap", options: candidates(player))
      end

      def pay_answer(_player, answer) = pay(answer)

      def finalize!(_player)
      end
    end
  end
end
