# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "If the modified creature was sacrificed, draw a card." (Lethal Throwdown): `Costs::Sacrifice` remembers
      # whether the creature sacrificed to pay the additional cost was modified as `state[:last_sacrificed_modified]`.
      class DrawIfSacrificedModified < Data.define
        include Effect

        LINE = /\AIf the modified creature was sacrificed, draw a card\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call = "draw_cards(1) if #{Effect::THIS}.state[:last_sacrificed_modified]"
      end
    end
  end
end
