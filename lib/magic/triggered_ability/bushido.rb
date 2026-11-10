module Magic
  class TriggeredAbility
    # Bushido N (rule 702.45): "Whenever this creature blocks or becomes blocked, it gets +N/+N until end of turn."
    # `Permanent` adds it on `Events::CreatureBlocked` for a creature with the keyword. A blocked attacker triggers
    # once, however many creatures block it; each instance of the keyword adds its N (they trigger separately and
    # the bonuses add up).
    class Bushido < TriggeredAbility
      def should_perform?
        blocker_trigger? || (event.attacker == actor && first_block_of_attacker?)
      end

      def call
        amount = actor.keywords.grep(Keywords::Bushido).sum(&:amount)
        pump(actor, amount, amount)
      end

      private

      def blocker_trigger? = event.blocker == actor

      def first_block_of_attacker?
        first = game.current_turn.events.find { _1.is_a?(Events::CreatureBlocked) && _1.attacker == actor }
        first.nil? || first.equal?(event)
      end
    end
  end
end
