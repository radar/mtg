module Magic
  class Choice
    # "You may remove a counter from ~. When you do, ...": accepting (`game.resolve_choice!`) removes one counter (of
    # any type) from the source permanent; declining (`game.skip_choice!`) does nothing. The effects after "When you
    # do" are run by a subclass after `super`, so they never run when it is declined. Callers add it only when
    # `can_pay?`. Like Choice::PayLife.
    class RemoveCounterFromSource < Magic::Choice::May
      def can_pay? = actor.counters.any?

      def resolve!
        actor.remove_counter(counter_type: actor.counters.first.class)
      end
    end
  end
end
