module Magic
  module Costs
    # "Return {this} to its owner's hand" as an activation cost. `Player#activate_ability` pays it after the activation
    # block unless the block already did (`pay_self_return`), so it is paid once.
    class SelfReturn
      attr_reader :permanent

      def initialize(permanent)
        @permanent = permanent
      end

      def paid? = !!@paid

      def can_pay?(_player = nil) = true

      def pay
        return if paid?

        @paid = true
        permanent.return_to_hand
      end

      def finalize!(_player)
      end
    end
  end
end
