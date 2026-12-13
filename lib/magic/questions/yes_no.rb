# frozen_string_literal: true

module Magic
  module Questions
    # true or false: pay an optional additional cost (kicker, bargain, gift), "you may".
    class YesNo < Question
      def invalid_reason(answer)
        "expected true or false, got #{answer.inspect}" unless answer == true || answer == false
      end
    end
  end
end
