module Magic
  module Actions
    class Cycle < Action
      attr_reader :card

      def initialize(card:, **args)
        @card = card
        super(**args)
      end

      def mana_cost
        @mana_cost ||= card.cycling_cost.tap { |cost| cost.for_use = AbilityUse.new(source: card) }
      end

      def pay_mana(payment)
        mana_cost.pay(player: player, payment: payment)
        self
      end

      def can_perform?
        card.zone.hand? && mana_cost.can_pay?(player)
      end

      def illegal_reason
        "#{card.name} is not in hand" unless in_permitted_zone?(card) && (card.zone.nil? || card.zone.hand?)
      end

      def perform
        mana_cost.finalize!(player)
        card.discard!
        card.cycling_effect!
      end

      private

      def questions
        [mana_payment_question(mana_cost, mana_cost.for_use, prompt: "Pay #{card.name}'s cycling cost")]
      end

      def apply_answer(question, answer)
        return super unless question.id == :mana

        payment = tap_mana_sources!(answer)
        payment == :auto ? mana_cost.auto_pay(player: player) : pay_mana(payment)
      end

      def answer_errors = mana_answer_errors
    end
  end
end
