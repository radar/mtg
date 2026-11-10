# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Eldrazi you control have "{T}: Add one mana of any color."" (Path of Annihilation): grants a tap-for-any-color
      # mana ability to every permanent of a type you control.
      class GrantAnyColorMana < Data.define(:permanent_type)
        include Rule

        LINE = /\A(?<type>[A-Z][\w-]*) you control have "\{T\}: Add one mana of any color\."?\.?\z/

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(permanent_type: CreatureType.singular(m[:type]))
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "GrantManaAbility"

        def class_source(name)
          <<~RUBY
            class AnyColorManaAbility < Magic::TapManaAbility
              choices :all
            end

            class #{name} < Abilities::Static::GrantActivatedAbilities
              def applies_to?(permanent) = permanent.controller == controller && permanent.type?(#{permanent_type.inspect})

              def granted_abilities = [AnyColorManaAbility]
            end
          RUBY
        end
      end
    end
  end
end
