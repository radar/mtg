module Magic
  module Costs
    class SelfSacrifice
      include Protocol::PaidWithoutChoice

      attr_reader :permanent
      def initialize(permanent)
        @permanent = permanent
      end

      def can_pay?(_player = nil) = true

      def pay
        permanent.sacrifice!
      end

      def finalize!(_player)
      end
    end
  end
end
