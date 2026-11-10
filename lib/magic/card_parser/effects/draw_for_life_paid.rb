# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "If you do, draw that many cards." after "you may pay any amount of life".
      class DrawForLifePaid < Data.define
        include Effect

        # EffectList strips the leading "If you do, " before parsing a sentence.
        LINE = /\A(?:If you do, )?draw that many cards\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call = "draw_cards(life_paid) if life_paid.positive?"
      end
    end
  end
end
