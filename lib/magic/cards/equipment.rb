module Magic
  module Cards
    class Equipment < Attachment
      TYPE_LINE = [T::Artifact, "Equipment"].freeze

      def self.legendary_artifact
        set_types(T::Super::Legendary, *Equipment::TYPE_LINE)
      end

      # `sorcery_speed: true` is "Equip only as a sorcery." (the reminder text on most Equipment; opt-in so that cards
      # written before it was modelled keep their specs).
      def self.equip(equip_cost, sorcery_speed: false)
        equip = Class.new(ActivatedAbility) do
          activate_only_as_sorcery if sorcery_speed

          # Fresh costs per activation: a cost tracks what's been paid towards it,
          # so reusing one would leave it paid after the first equip.
          define_method(:costs) do
            equip_cost.map { |cost| cost.is_a?(Costs::Mana) ? Costs::Mana.new(cost.cost.dup) : cost }
          end

          def target_choices
            creatures_you_control
          end

          # So "Equip abilities that target this creature cost {2} less" (Dwarven Mauler) can tell it apart.
          def equip? = true

          def resolve!(target:)
            source.attach_to!(target)
          end
        end

        # Named, so a game holding a Permanent that uses this ability can be Marshal-dumped.
        const_set(:EquipAbility, equip)

        define_method(:activated_abilities) do
          [equip]
        end
      end
    end
  end
end
