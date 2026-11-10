module Magic
  module Cards
    BranchingEvolution = Enchantment("Branching Evolution") do
      cost generic: 2, green: 1
    end

    class BranchingEvolution < Enchantment
      # "If one or more +1/+1 counters would be put on a creature you control, twice that many +1/+1 counters are put
      # on that creature instead."
      def replacement_effects = ReplacementEffect::PlusOneCountersOnYourCreaturesDoubler.registrations
    end
  end
end
