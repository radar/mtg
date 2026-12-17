module Magic
  module Cards
    CollectiveInferno = Enchantment("Collective Inferno") do
      cost generic: 3, red: 2
      convoke
    end

    class CollectiveInferno < Enchantment
      def entry_type_choice(permanent) = Magic::Choice::ChooseCreatureTypeForPermanent.new(actor: permanent)

      # Double all damage that sources you control of the chosen type would deal.
      def replacement_effects = ReplacementEffect::ChosenTypeDamageDoubler.registrations
    end
  end
end
