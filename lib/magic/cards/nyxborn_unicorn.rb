module Magic
  module Cards
    NyxbornUnicorn = Creature("Nyxborn Unicorn") do
      enchantment_creature_type("Unicorn")
      cost generic: 1, white: 1
      keywords :mentor
      bestow Costs::Mana.new(generic: 3, white: 1)
      power 2
      toughness 2
    end

    class NyxbornUnicorn < Creature
      # "Enchanted creature gets +2/+2 and has mentor." Mentor itself is TriggeredAbility::Mentor, run by Permanent.
      def power_modification = 2

      def toughness_modification = 2

      def keyword_grants = [Keywords::MENTOR]
    end
  end
end
