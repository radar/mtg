module Magic
  module Costs
    class Tap
      def pay(permanent)
        permanent.tap!
      end

      # `can_pay?(player)` alone (as `ActivateAbility#can_be_activated?` asks) can't know the permanent yet.
      def can_pay?(_player = nil, permanent = nil)
        permanent.nil? || permanent.untapped?
      end

      def finalize!(_player)
      end
    end
  end
end
