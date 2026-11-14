module Magic
  module Costs
    class Sacrifice
      attr_reader :permanent, :choices
      def initialize(permanent, choices)
        @permanent = permanent
        @choices = choices
      end

      def can_pay?(_player = nil) = choices.any?

      # The last permanent sacrificed to pay this cost is remembered on the source ("damage equal to the
      # sacrificed creature's power"): `source.state[:last_sacrificed]`.
      def pay(payment:)
        if permanent.respond_to?(:state)
          permanent.state[:last_sacrificed] = payment
          # Counters and attachments are gone once it is sacrificed, so "if the modified creature was sacrificed"
          # reads this.
          permanent.state[:last_sacrificed_modified] = payment.respond_to?(:modified?) && payment.modified?
        end
        payment.sacrifice!
      end

      def finalize!(_player)
      end
    end
  end
end
