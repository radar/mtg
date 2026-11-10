module Magic
  module Cards
    RecklessPyrosurfer = Creature("Reckless Pyrosurfer") do
      cost generic: 1, red: 1
      creature_type "Human Scout"
      keywords :haste
      power 2
      toughness 2
    end

    class RecklessPyrosurfer < Creature
      # Landfall -- Whenever a land you control enters, this creature gains battle cry until end of turn.
      class LandfallTrigger < TriggeredAbility::Landfall
        def should_perform? = you?

        def call
          give_keyword actor, :battle_cry
        end
      end

      # Battle cry itself is the engine's `TriggeredAbility::BattleCry`; each landfall this turn adds an instance.
      def event_handlers
        super.merge(Events::Landfall => LandfallTrigger)
      end
    end
  end
end
