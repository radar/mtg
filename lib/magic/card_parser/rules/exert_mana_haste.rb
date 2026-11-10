# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "{R}, {T}, Exert ~: Add {R}{R}. If that mana is spent on a creature spell, it gains haste until end of turn."
      # (Arena of Glory) -> a mana ability whose mana carries `ManaRestriction::HasteForCreatureSpell`. Exerting is
      # `cannot_untap_next_turn!` on the source.
      class ExertManaHaste < Data.define(:cost, :mana)
        include Rule

        LINE = /\A(?<cost>(?:\{[WUBRG\d]\})+), \{T\}, Exert ~: Add (?<mana>(?:\{[WUBRG]\})+)\. If that mana is spent on a creature spell, it gains haste until end of turn\.?\z/

        def self.parse(line)
          m = LINE.match(line)
          new(cost: m[:cost], mana: ManaCost.parse(m[:mana])) if m
        end

        def hook = :activated_abilities
        def class_base_name = "ExertManaAbility"

        def class_source(name)
          produced = mana.map { |color, amount| "#{color}: #{amount}" }.join(", ")
          <<~RUBY
            class #{name} < Magic::ManaAbility
              costs "#{cost}, {T}"

              def mana_produced = { #{produced} }

              def mana_restriction = ManaRestriction::HasteForCreatureSpell.new

              def resolve!
                super
                source.cannot_untap_next_turn!
              end
            end
          RUBY
        end
      end
    end
  end
end
