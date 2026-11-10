module Magic
  class TriggeredAbility
    # Battle cry (rule 702.91): "Whenever this creature attacks, each other attacking creature gets +1/+0 until end of
    # turn." Each instance of the keyword triggers separately, so a creature that gained it twice gives +2/+0.
    # `Permanent#dispatch_event_handlers` adds this to a permanent with the keyword on `CreatureAttacked`.
    class BattleCry < TriggeredAbility
      def should_perform? = event.attacker == actor

      def call
        instances = actor.keywords.count { _1 == Keywords::BATTLE_CRY || _1.is_a?(Keywords::BATTLE_CRY) }
        instances.times do
          game.battlefield.creatures.attacking.reject { _1 == actor }.each { pump _1, 1, 0 }
        end
      end
    end
  end
end
