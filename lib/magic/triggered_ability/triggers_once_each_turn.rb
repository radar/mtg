module Magic
  class TriggeredAbility
    # "This ability triggers only once each turn." The mark is set in `trigger!`, when the ability triggers, so
    # simultaneous events (a board wipe killing several creatures) queue one trigger, not one per event. Setting it in
    # `call` is too late: every event before the first resolution would queue another trigger.
    #
    # The mark goes on the permanent that has the ability: `actor` by default. A card that grants the ability to
    # other permanents ("Elves you control have '... This ability triggers only once each turn.'") overrides
    # `holder` to return the permanent that has the granted copy, and `key` to `[self.class, actor]`, since each
    # granting source gives its own copy of the ability (CR 113.2c).
    module TriggersOnceEachTurn
      def trigger!
        return false if holder.triggered_once_this_turn?(key)
        return false unless super

        holder.trigger_once_this_turn!(key)
        true
      end

      private

      def holder = actor
      def key = self.class
    end
  end
end
