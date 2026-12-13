# frozen_string_literal: true

module Magic
  module Questions
    # Pay a mana cost. `cost` is the cost as a symbol hash (`{ generic: 1, green: 1 }`), copied so the
    # question stays plain data. The answer is `:auto` (the engine picks the mana, `Costs::Mana#auto_pay`) or
    # a payment hash in the shape `pay_mana` takes (`{ generic: { green: 1 }, green: 1 }`), which the cost
    # itself checks as it is paid.
    class ManaPayment < Question
      attr_reader :cost

      def initialize(cost:, **)
        super(**)
        @cost = cost.dup
      end

      def invalid_reason(answer)
        return nil if answer == :auto || answer.is_a?(Hash)

        "expected :auto or a payment Hash, got #{answer.inspect}"
      end
    end
  end
end
