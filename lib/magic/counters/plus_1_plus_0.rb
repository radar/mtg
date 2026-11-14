module Magic
  module Counters
    # "+1/+0 counters" (Clockwork Steed, Balduvian Hydra).
    class Plus1Plus0
      def power_modification
        1
      end

      def toughness_modification
        0
      end
    end
  end
end
