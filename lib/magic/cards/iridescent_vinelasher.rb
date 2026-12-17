module Magic
  module Cards
    IridescentVinelasher = Creature("Iridescent Vinelasher") do
      cost black: 1
      creature_type("Lizard Assassin")
      power 1
      toughness 2
      offspring black: 1
    end

    class IridescentVinelasher < Creature
      # Landfall -- Whenever a land you control enters, this creature deals 1 damage to target opponent.
      class LandfallTrigger < TriggeredAbility::Landfall
        def should_perform? = you?

        def target_choice = PingChoice.new(actor:)
      end

      class PingChoice < Magic::Choice::TargetOpponent
        def resolve!(target:) = deal_damage(1, to: target)
      end

      def event_handlers = super.merge(Events::Landfall => LandfallTrigger)
    end
  end
end
