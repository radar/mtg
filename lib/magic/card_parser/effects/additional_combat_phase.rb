# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "After this phase, there is an additional combat phase." (Aurelia, the Warleader): `Turn#queue_additional_combat!`,
      # which sends the turn from end of combat back to beginning of combat once.
      class AdditionalCombatPhase < Data.define
        include Effect

        LINE = /\AAfter this phase, there is an additional combat phase\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call = "game.current_turn.queue_additional_combat!"
      end
    end
  end
end
