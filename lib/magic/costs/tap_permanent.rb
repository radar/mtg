module Magic
  module Costs
    # Tapping a particular untapped permanent other than the ability's source, e.g. the Equipment granting the ability
    # ("Equipped creature has "{1}, {T}, Tap Fishing Pole: ..."""). Paid as the other costs are finalized.
    class TapPermanent
      attr_reader :permanent

      def initialize(permanent)
        @permanent = permanent
      end

      def can_pay?(_player = nil) = unpayable_reason.nil?

      def unpayable_reason
        return "there is nothing to tap" if permanent.nil?

        "#{permanent.name} is already tapped" if permanent.tapped?
      end

      def finalize!(_player)
        permanent.tap!
      end
    end
  end
end
