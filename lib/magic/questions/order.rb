# frozen_string_literal: true

module Magic
  module Questions
    # Put every one of `options` in an order, as an Array: cards going back on top of a library, triggers
    # put on the stack at the same time.
    class Order < Question
      def invalid_reason(answer)
        return "expected an Array, got #{answer.inspect}" unless answer.is_a?(Array)
        return "must order every option exactly once" unless answer.size == options.size && answer.all? { |option| answer.count(option) == options.count(option) }

        nil
      end
    end
  end
end
