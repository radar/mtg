module Magic
  class ReplacementEffect
    # "If one or more +1/+1 counters would be put on a creature you control, twice that many
    # +1/+1 counters are put on that creature instead."
    class PlusOneCountersOnYourCreaturesDoubler < CounterAmountChange
      def self.matchers = [Effects::AddCounterToPermanent]

      def applies?(effect)
        effect.counter_type == Counters::Plus1Plus1 &&
          effect.target.creature? &&
          effect.target.controller == receiver.controller
      end

      private

      def new_amount(amount) = amount * 2
    end
  end
end
