# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Destroy each artifact, creature, and enchantment with mana value less than or equal to the amount of {E}
      # paid this way." Paying nothing still destroys mana value 0 permanents.
      class DestroyEachByEnergyPaid < Data.define(:types)
        include Effect

        LINE = /\ADestroy each (?<types>[a-z]+(?:, [a-z]+)*,? and [a-z]+) with mana value less than or equal to the amount of \{E\} paid this way\.?\z/

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(types: m[:types].split(/, and |, | and /).map(&:capitalize))
        end

        def resolve_call
          "Magic::Permanent.move_together(battlefield.by_any_type(#{types.map(&:inspect).join(', ')}).select { _1.mana_value <= energy_paid }, &:destroy!)"
        end
      end
    end
  end
end
