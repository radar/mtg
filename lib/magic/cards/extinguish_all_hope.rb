module Magic
  module Cards
    ExtinguishAllHope = Sorcery("Extinguish All Hope") do
      cost generic: 4, black: 2

      def resolve!
        Permanent.move_together(creatures.non("Enchantment")) { destroy(_1) }

        super
      end
    end
  end
end
