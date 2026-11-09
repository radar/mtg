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
        game.notify!(Events::CardCycled.new(player: player, card: card))
      end
    end
  end
end
