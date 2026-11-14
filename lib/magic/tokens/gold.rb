module Magic
  module Tokens
    # "Sacrifice this token: Add one mana of any color."
    Gold = Token.create("Gold") do
      type T::Artifact, "Gold"
      power 0
      toughness 0

      def activated_abilities = [self.class::ManaAbility]
    end

    Gold.const_set(:ManaAbility, Class.new(ManaAbility) do
      costs "Sacrifice {this}"
      choices :all
    end)
  end
end
