# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "{T}: Add two mana in any combination of colors. Spend this mana only to cast Elemental spells or activate
      # abilities of Elemental sources." (Flamebraider) A tap mana ability whose `choose` takes the combination (a
      # color for both mana, an array of two colors, or a `{ color => count }` hash totalling two) and whose mana is
      # restricted to spells and sources of one creature type (`ManaRestriction::OfType`).
      class TapForTwoManaOfType < Data.define(:type)
        include Rule

        LINE = /\A\{T\}: Add two mana in any combination of colors\. Spend this mana only to cast (?<type>[A-Z][\w-]*) spells or activate abilities of \k<type> sources\.?\z/

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(type: m[:type])
        end

        def hook = :activated_abilities
        def class_base_name = "AddTwoMana"

        def class_source(name)
          <<~RUBY
            class #{name} < Magic::TapManaAbility
              choices :all

              def choose(colors)
                @mix = case colors
                       when Symbol then { colors => 2 }
                       when Array then colors.tally
                       else colors.to_h
                       end
                raise ArgumentError, "choose two mana, got \#{@mix.inspect}" unless @mix.values.sum == 2

                super(@mix.keys.first)
              end

              def resolve!
                raise ArgumentError, "choose two mana in any combination of colors" unless @mix
                raise ArgumentError, "invalid colors \#{@mix.keys.inspect}" unless (@mix.keys - choices).empty?

                super
              end

              def mana_produced = @mix

              def mana_restriction = ManaRestriction::OfType.new(type: #{type.inspect})
            end
          RUBY
        end
      end
    end
  end
end
