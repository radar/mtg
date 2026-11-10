# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "If you do, you gain X life and draw X cards, where X is that creature's power." (Disciple of Freyalise)
      # Follows "you may sacrifice another creature": runs inside the generated `SacrificeChoice#resolve!`, where
      # `sacrificed` is the permanent just sacrificed (its power is still readable).
      class GainLifeDrawForSacrificedPower < Data.define
        include Effect

        LINE = /\A(?:If you do, )?(?:you )?gain X life and draw X cards, where X is that creature's power\.?\z/i

        def self.parse(text)
          new if LINE.match(text)
        end

        def resolve_call
          <<~RUBY.chomp
            amount = sacrificed.power
            gain_life amount
            draw_cards(amount) if amount.positive?
          RUBY
        end
      end
    end
  end
end
