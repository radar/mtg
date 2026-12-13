module Magic
  module Costs
    class SacrificeKicker
      def initialize
        @paid = false
      end

      # What a UI offers to sacrifice for "Kicker—Sacrifice a creature" (Primal Growth); a card that restricts it overrides.
      def choices_for(player) = player.creatures.to_a

      def can_pay?(player) = choices_for(player).any?

      def question(player, id: :cost)
        Questions::PickOne.new(id:, prompt: "Choose a creature to sacrifice", options: choices_for(player))
      end

      def pay_answer(player, answer) = pay(player:, payment: answer)

      def pay(player:, payment:)
        payment.sacrifice!
        @paid = true
      end

      def paid?
        @paid
      end
    end
  end
end
