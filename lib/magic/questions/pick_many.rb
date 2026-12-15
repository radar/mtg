# frozen_string_literal: true

module Magic
  module Questions
    # Pick between `min` and `max` of `options`, as an Array: "up to two targets", "choose two modes",
    # "sacrifice two creatures". `distinct: false` allows the same option more than once (a mode budget that
    # repeats modes).
    class PickMany < Question
      attr_reader :min, :max

      def initialize(min:, max: min, distinct: true, **)
        super(**)
        @min = min
        @max = max
        @distinct = distinct
      end

      def distinct? = @distinct

      def invalid_reason(answer)
        return "expected an Array, got #{answer.inspect}" unless answer.is_a?(Array)
        return "expected #{count_text} options, got #{answer.size}" unless (min..max).cover?(answer.size)

        stray = answer.reject { |option| option?(option) }
        return "#{stray.inspect} #{stray.size == 1 ? 'is' : 'are'} not among the options" if stray.any?
        return "the options must be different" if distinct? && answer.uniq.size != answer.size

        nil
      end

      private

      def count_text = min == max ? min.to_s : "#{min} to #{max}"
    end
  end
end
