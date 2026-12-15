module Magic
  module Costs
    class SelfExile
      attr_reader :permanent
      def initialize(permanent)
        @permanent = permanent
      end

      include Protocol::PaidWithoutChoice

      def can_pay?(_player = nil) = true

      def pay
        permanent.exile!
      end

      def finalize!(_player)
      end
    end
  end
end
