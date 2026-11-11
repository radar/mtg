module Magic
  module Costs
    # "Put a page counter on {this}" as an activation cost (Mazemind Tome). Always payable.
    class AddCounter
      attr_reader :source, :counter_type

      def initialize(source, counter_type)
        @source = source
        @counter_type = counter_type
      end

      def can_pay?(_player = nil) = true

      def finalize!(_player)
        source.add_counter(counter_type)
      end
    end
  end
end
