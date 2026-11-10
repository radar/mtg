# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Creatures without flying can't block this turn." (Sundering Eruption). A turn-wide rule on `Turn`, so it also
      # covers creatures that enter later this turn.
      class NonflyersCantBlock < Data.define
        include Effect

        LINE = /\ACreatures without flying can't block this turn\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call = "game.current_turn.prevent_nonflyers_from_blocking!"
      end
    end
  end
end
