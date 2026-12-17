# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Sacrifice all creatures you control." / "Sacrifice all artifacts you control."
      class SacrificeAll < Data.define(:type)
        include Effect

        LINE = /\ASacrifice all (?<type>creature|artifact|enchantment|land|planeswalker)s you control\.?\z/i

        def self.parse(text)
          new(type: $~[:type].capitalize) if LINE.match(text)
        end

        def resolve_call
          "Magic::Permanent.move_together(battlefield.controlled_by(controller).by_any_type(#{type.inspect}).to_a, &:sacrifice!)"
        end
      end
    end
  end
end
