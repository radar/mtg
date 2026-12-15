module Magic
  module Costs
    # "Return {this} to its owner's hand" as an activation cost.
    class SelfReturn
      attr_reader :permanent

      def initialize(permanent)
        @permanent = permanent
      end

      include Protocol::PaidWithoutChoice

      def can_pay?(_player = nil) = true

      def pay
        permanent.return_to_hand
      end

      def finalize!(_player)
      end
    end
  end
end
