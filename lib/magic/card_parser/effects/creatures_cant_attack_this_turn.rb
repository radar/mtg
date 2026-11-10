# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Creatures can't attack this turn."
      class CreaturesCantAttackThisTurn < Data.define
        include Effect

        LINE = /\ACreatures can't attack this turn\.?\z/i

        def self.parse(text)
          new if LINE.match(text)
        end

        def resolve_call = "game.current_turn.prevent_attacks!"
      end
    end
  end
end
