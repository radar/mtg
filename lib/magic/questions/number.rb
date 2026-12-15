# frozen_string_literal: true

module Magic
  module Questions
    # An Integer between `min` and `max` (nil `max`: no upper bound): X, an amount of energy or life.
    class Number < Question
      attr_reader :min, :max

      def initialize(min: 0, max: nil, **)
        super(**)
        @min = min
        @max = max
      end

      def invalid_reason(answer)
        return "expected an Integer, got #{answer.inspect}" unless answer.is_a?(Integer)
        return "must be at least #{min}" if answer < min
        return "must be at most #{max}" if max && answer > max

        nil
      end
    end
  end
end
