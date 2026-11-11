# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # A characteristic-defining power ("*/4"): "~'s power is equal to the number of colors
      # among permanents you control." The card's base power is 0 and this static ability adds
      # the count, recomputed with continuous effects.
      class CharacteristicPower < Data.define(:count, :toughness_follows)
        include Rule

        # "... and its toughness is equal to that number plus 1" (Nethergoyf, printed "*/1+*"): the toughness
        # follows the same count, on top of the printed base toughness.
        LINE = /\A~'s power is equal to (?<count>[^.]+?)(?<toughness> and its toughness is equal to that number plus \d+)?\.?\z/i
        # "~'s power and toughness are each equal to the number of creatures you control." (Crusader of Odric, "*/*"):
        # both follow the count from a base of 0.
        BOTH = /\A~'s power and toughness are each equal to (?<count>[^.]+?)\.?\z/i

        def self.parse(line)
          if (m = BOTH.match(line))
            count = Count.parse(m[:count]) or return
            return new(count:, toughness_follows: true)
          end
          return unless (m = LINE.match(line))

          count = Count.parse(m[:count]) or return
          new(count:, toughness_follows: !m[:toughness].nil?)
        end

        def kinds = %i[creature]
        def hook = :static_abilities
        def class_base_name = "CharacteristicPower"

        def class_source(name)
          <<~RUBY
            class #{name} < Abilities::Static::PowerAndToughnessModification
              def applicable_targets = [source]

              def power_modification = #{count}

              def toughness_modification = #{toughness_follows ? count : 0}
            end
          RUBY
        end
      end
    end
  end
end
