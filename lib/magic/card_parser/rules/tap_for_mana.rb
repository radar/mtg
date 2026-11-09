# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "{T}: Add {G}{G}{G}."
      #
      # "{T}: Add {R}. ~ deals 1 damage to you." (a pain land) also hurts the controller.
      class TapForMana < Data.define(:mana, :damage)
        include Rule

        LINE = /\A\{T\}: Add (?<mana>(?:\{[WUBRGC]\})+)\.?(?: ~ deals (?<damage>\d+) damage to you\.?)?\z/

        def initialize(mana:, damage: nil) = super

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(mana: ManaCost.parse(m[:mana]), damage: m[:damage]&.to_i)
        end

        def hook = :activated_abilities
        def class_base_name = "ManaAbility"

        def class_source(name)
          args = mana.map { |color, amount| "#{color}: #{amount}" }.join(", ")
          <<~RUBY
            class #{name} < Magic::TapManaAbility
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
