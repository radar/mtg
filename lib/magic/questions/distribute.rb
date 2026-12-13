# frozen_string_literal: true

module Magic
  module Questions
    # Divide `total` among `options`, as `{ option => amount }`: divided damage or counters, combat damage
    # among blockers. Each option that gets anything gets at least `min_each`.
    #
    # `default` is the division the engine would make without being asked (combat damage: lethal to each
    # blocker in order), when there is one; an agent with no preference can answer with it.
    class Distribute < Question
      attr_reader :total, :min_each, :default

      def initialize(total:, min_each: 1, default: nil, **)
        super(**)
        @total = total
        @min_each = min_each
        @default = default&.dup
      end

      def invalid_reason(answer)
        return "expected a Hash of option => amount, got #{answer.inspect}" unless answer.is_a?(Hash)

        stray = answer.keys.reject { |option| option?(option) }
        return "#{stray.inspect} #{stray.size == 1 ? 'is' : 'are'} not among the options" if stray.any?
        return "amounts must be Integers" unless answer.values.all?(Integer)
        return "each amount must be at least #{min_each}" if answer.values.any? { |amount| amount < min_each }
        return "amounts must add up to #{total}, got #{answer.values.sum}" unless answer.values.sum == total

        nil
      end
    end
  end
end
