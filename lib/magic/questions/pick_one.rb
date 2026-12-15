# frozen_string_literal: true

module Magic
  module Questions
    # Pick exactly one of `options`: a single target, a colour of mana, one mode.
    class PickOne < Question
      def invalid_reason(answer)
        "#{answer.inspect} is not one of the options" unless option?(answer)
      end
    end
  end
end
