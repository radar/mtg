module Magic
  module Cards
    class Creature < Card
      POWER = 0
      TOUGHNESS = 0

      def base_power = prototyped ? self.class::PROTOTYPE[:power] : self.class::POWER

      def base_toughness = prototyped ? self.class::PROTOTYPE[:toughness] : self.class::TOUGHNESS

      # A creature card's power off the battlefield (hand, library, graveyard, exile, or as a spell on the stack):
      # printed power plus "creature spells you control and creature cards you own ... get +N/+N" (The Muckslinger Gang).
      def power = base_power.to_i + outside_battlefield_power_toughness[0]

      def toughness = base_toughness.to_i + outside_battlefield_power_toughness[1]

      # Battlefield static abilities answering `outside_battlefield_power_toughness(card)` with `[power, toughness]`.
      # A permanent's own power and toughness are worked out by ContinuousEffects instead.
      def outside_battlefield_power_toughness
        return [0, 0] unless game && !zone&.battlefield?

        game.battlefield.static_abilities.each_with_object([0, 0]) do |ability, total|
          next unless ability.respond_to?(:outside_battlefield_power_toughness)

          power, toughness = ability.outside_battlefield_power_toughness(self)
          total[0] += power
          total[1] += toughness
        end
      end
    end
  end
end
