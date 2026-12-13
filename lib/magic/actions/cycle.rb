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

      # Paying the cycling cost doesn't move the card, so the whole check can run before it is paid.
      def proposal_illegal_reason = illegal_reason

      def perform
        mana_cost.finalize!(player)
        card.discard!
        card.cycling_effect!
      end

      private

      def questions
        [Questions::ManaPayment.new(id: :mana, prompt: "Pay #{card.name}'s cycling cost", cost: mana_cost.cost)]
      end

      def apply_answer(question, answer)
        return super unless question.id == :mana

        answer == :auto ? mana_cost.auto_pay(player: player) : pay_mana(answer)
      end

      def answer_errors = [Costs::Mana::CannotPay]
    end
  end
end
