module Magic
  module Tokens
    # "{T}: Add {C}. This mana can't be spent to cast a nonartifact spell."
    Powerstone = Token.create("Powerstone") do
      type T::Artifact, "Powerstone"
      power 0
      toughness 0

      def activated_abilities = [self.class::ManaAbility]
    end

    Powerstone.const_set(:ManaAbility, Class.new(TapManaAbility) do
      choices :colorless

      def mana_restriction = ManaRestriction::NotNonartifactSpell.new
    end)
  end
end
