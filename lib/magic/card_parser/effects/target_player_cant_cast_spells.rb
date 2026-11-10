# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Target player can't cast spells this turn."
      class TargetPlayerCantCastSpells < Data.define
        include Effect

        LINE = /\ATarget player can't cast spells this turn\.?\z/i

        def self.parse(text)
          new if LINE.match(text)
        end

        def target_choices = "game.players"
        def resolve_call = "target.limit_spells_this_turn!(0)"
      end
    end
  end
end
