# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "{T}: Add {G}{G}{G}."
      #
      # "{T}: Add {R}. ~ deals 1 damage to you." (a pain land) also hurts the controller.
      #
      # "{T}: Add {G}{G}{G}{G}. Activate only if <condition>." adds a requirement (a `Condition`).
      #
      # "{T}: Add {G} for each Elf on the battlefield." multiplies the mana by a `Count`.
      #
      # "{T}: Add {R}. If that mana is spent on a Dragon creature spell, it gains haste until end of turn." (Carnelian Orb
      # of Dragonkind): the mana carries `ManaRestriction::HasteForCreatureSpell` (the type is optional).
      #
      # "{T}: Add {R}. When that mana is spent to cast a red instant or sorcery spell, copy that spell and you may choose
      # new targets for the copy." (Pyromancer's Goggles): `ManaRestriction::CopyColoredInstantOrSorcery`.
      class TapForMana < Data.define(:mana, :damage, :extra_cost, :only_if, :per, :haste)
        include Rule

        LINE = /\A\{T\}(?:, (?<extra>Sacrifice an? (?:creature|artifact|land|enchantment)))?: Add (?<mana>(?:\{[WUBRGC]\})+)(?: for each (?<per>[^.]+))?\.?(?: ~ deals (?<damage>\d+) damage to you\.?)?(?: If that mana is spent on an? (?:(?<haste_type>[A-Z][\w-]*) )?(?<haste>creature) spell, it gains haste until end of turn\.)?(?: When that mana is spent to cast an? (?<copy_color>white|blue|black|red|green) instant or sorcery spell, copy that spell and you may choose new targets for the copy\.)?(?: Activate only if (?<only_if>[^.]+)\.)?\z/

        def initialize(mana:, damage: nil, extra_cost: nil, only_if: nil, per: nil, haste: nil) = super

        def self.parse(line)
          return unless (m = LINE.match(line))

          only_if = Condition.parse(m[:only_if]) if m[:only_if]
          return if m[:only_if] && !only_if

          per = Count.parse(m[:per]) if m[:per]
          return if m[:per] && !per

          haste = "ManaRestriction::HasteForCreatureSpell.new#{"(type: #{m[:haste_type].inspect})" if m[:haste_type]}" if m[:haste]
          haste = "ManaRestriction::CopyColoredInstantOrSorcery.new(source:, color: :#{m[:copy_color]})" if m[:copy_color]
          new(mana: ManaCost.parse(m[:mana]), damage: m[:damage]&.to_i, extra_cost: m[:extra], only_if:, per:, haste:)
        end

        def hook = :activated_abilities
        def class_base_name = "ManaAbility"

        def class_source(name)
          args = mana.map { |color, amount| "#{color}: #{per ? "#{amount} * (#{per})" : amount}" }.join(", ")
          args = "{ #{args} }, restriction: #{haste}" if haste
          base = extra_cost ? "Magic::ManaAbility\n  costs #{"{T}, #{extra_cost}".inspect}\n" : "Magic::TapManaAbility"
          <<~RUBY
            class #{name} < #{base}#{"\n  def requirements_met? = super && (#{only_if})\n" if only_if}
              def resolve!
                source.controller.add_mana(#{args})#{"\n    deal_damage #{damage}, to: source.controller" if damage}
              end
            end
          RUBY
        end
      end
    end
  end
end
