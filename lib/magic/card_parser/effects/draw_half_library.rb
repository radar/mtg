# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Draw cards equal to half the number of cards in your library, rounded up." (Tamiyo, Inquisitive Student -7).
      # Counted once, when the effect resolves.
      class DrawHalfLibrary < Data.define
        include Effect

        LINE = /\ADraw cards equal to half the number of cards in your library, rounded up\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call = "draw_cards((controller.library.count / 2.0).ceil)"
      end
    end
  end
end
