# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Destroy each artifact with mana value X or less." / "Destroy each creature with mana value 3 or less."
      # X is the spell's X (`value_for_x`, see EffectList#spell_source).
      # "Destroy all creatures." (Day of Judgment) is the same without a limit.
      class DestroyEach < Data.define(:type, :limit)
        include Effect

        TYPES = "artifact|creature|enchantment|land|planeswalker"
        LINE = /\ADestroy (?:each (?<type>#{TYPES})|all (?<types>#{TYPES})s)(?: with mana value (?<limit>X|\d+) or less)?\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          limit = m[:limit] && (m[:limit].upcase == "X" ? "value_for_x" : m[:limit].to_i)
          new(type: (m[:type] || m[:types]).capitalize, limit: limit)
        end

        def uses_x? = limit == "value_for_x"

        def resolve_call
          filter = limit ? ".select { _1.mana_value <= #{limit} }" : ""
          "Magic::Permanent.move_together(battlefield.by_any_type(#{type.inspect})#{filter}, &:destroy!)"
        end
      end
    end
  end
end
