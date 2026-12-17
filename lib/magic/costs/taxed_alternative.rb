module Magic
  module Costs
    # 601.2f, 903.8. The alternative replaces only the printed mana cost.
    # The mana portion still receives cost increases and reductions.
    class TaxedAlternative < Mana
      def initialize(alternative)
        super({})
        @alternative = alternative
      end

      def zero? = false

      def can_pay?(player)
        super && (@alternative.paid? || @alternative.can_pay?(player))
      end

      def pay(player:, payment:)
        return super if payment.is_a?(Hash)
        raise ArgumentError, "Alternative already paid" if @alternative.paid?

        @alternative.pay(player:, payment:)
      end

      def finalize!(player)
        unless @alternative.paid? || @alternative.is_a?(EnergyAlternativeCost)
          raise ArgumentError, "Alternative cost is unpaid"
        end

        super
        @alternative.finalize!(player)
      end
    end
  end
end
