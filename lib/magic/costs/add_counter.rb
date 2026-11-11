module Magic
  module Costs
    # "Put a page counter on {this}" as an activation cost (Mazemind Tome). Always payable.
    class AddCounter
      attr_reader :counter_type, :target

      def initialize(counter_type:, target:)
        @counter_type = counter_type
        @target = target
      end

      def can_pay?(_player = nil) = true

      def finalize!(_player)
        target.add_counter(counter_type)
      end
    end
  end
end
