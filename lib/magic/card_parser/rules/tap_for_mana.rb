# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "{T}: Add {G}{G}{G}."
      #
      # "{T}: Add {R}. ~ deals 1 damage to you." (a pain land) also hurts the controller.
      #
      # "{T}: Add {G}{G}{G}{G}. Activate only if <condition>." adds a requirement (a `Condition`).
      class TapForMana < Data.define(:mana, :damage, :extra_cost, :only_if)
        include Rule

        LINE = /\A\{T\}(?:, (?<extra>Sacrifice an? (?:creature|artifact|land|enchantment)))?: Add (?<mana>(?:\{[WUBRGC]\})+)\.?(?: ~ deals (?<damage>\d+) damage to you\.?)?(?: Activate only if (?<only_if>[^.]+)\.)?\z/

        def initialize(mana:, damage: nil, extra_cost: nil, only_if: nil) = super

        def self.parse(line)
          return unless (m = LINE.match(line))

          only_if = Condition.parse(m[:only_if]) if m[:only_if]
          return if m[:only_if] && !only_if

          new(mana: ManaCost.parse(m[:mana]), damage: m[:damage]&.to_i, extra_cost: m[:extra], only_if:)
        end

        def hook = :activated_abilities
        def class_base_name = "ManaAbility"

        def class_source(name)
          args = mana.map { |color, amount| "#{color}: #{amount}" }.join(", ")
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
