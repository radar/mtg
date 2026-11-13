# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Eldrazi you control have "{T}: Add one mana of any color."" (Path of Annihilation): grants a tap-for-any-color
      # mana ability to every permanent of a type you control.
      #
      # "Enchanted land has "{T}: Add two mana of any one color."" (New Horizons): the same for the Aura's host, and
      # "two mana of any one color" adds two of the chosen colour.
      class GrantAnyColorMana < Data.define(:permanent_type, :amount)
        include Rule

        LINE = /\A(?:(?<type>[A-Z][\w-]*) you control have|(?<enchanted>Enchanted land) has) "\{T\}: Add (?<amount>one|two) mana of any (?:one )?color\."?\.?\z/

        def initialize(permanent_type:, amount: 1) = super

        def self.parse(line)
          return unless (m = LINE.match(line))
          # "one mana of any one color" / "two mana of any color" aren't printed wordings.
          return if (m[:amount] == "two") != line.include?("any one color")

          new(permanent_type: m[:enchanted] ? :enchanted : CreatureType.singular(m[:type]), amount: m[:amount] == "two" ? 2 : 1)
        end

        def kinds = permanent_type == :enchanted ? %i[aura] : PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "GrantManaAbility"

        def class_source(name)
          applies = if permanent_type == :enchanted
                      "permanent == @source.attached_to"
                    else
                      "permanent.controller == controller && permanent.type?(#{permanent_type.inspect})"
                    end
          <<~RUBY
            class AnyColorManaAbility < Magic::TapManaAbility
              choices :all#{"\n\n  def mana_produced = { choice => #{amount} }" if amount > 1}
            end

            class #{name} < Abilities::Static::GrantActivatedAbilities
              def applies_to?(permanent) = #{applies}

              def granted_abilities = [AnyColorManaAbility]
            end
          RUBY
        end
      end
    end
  end
end
