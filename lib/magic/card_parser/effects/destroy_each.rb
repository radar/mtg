# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Destroy each artifact with mana value X or less." / "Destroy each creature with mana value 3 or less."
      # X is the spell's X (`value_for_x`, see EffectList#spell_source).
      class DestroyEach < Data.define(:type, :limit)
        include Effect

        LINE = /\ADestroy each (?<type>artifact|creature|enchantment|land|planeswalker) with mana value (?<limit>X|\d+) or less\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(type: m[:type].capitalize, limit: m[:limit].upcase == "X" ? "value_for_x" : m[:limit].to_i)
        end

        def uses_x? = limit == "value_for_x"

        def resolve_call
          "battlefield.by_any_type(#{type.inspect}).select { _1.mana_value <= #{limit} }.each(&:destroy!)"
        end
      end
    end
  end
end
