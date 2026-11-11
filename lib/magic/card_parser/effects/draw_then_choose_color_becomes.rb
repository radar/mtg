# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Draw a card, then choose a color. ~ becomes the chosen color." (Puca's Eye). The draw happens, then a
      # `Choice::ChooseColorBecomes` asks for the color and makes the permanent that color with no duration.
      class DrawThenChooseColorBecomes < Data.define
        include Effect

        SPAN = /draw a card, then choose a color\. ~ becomes the chosen color\./i
        LINE = /\A#{SPAN}\z/

        def self.parse(text) = LINE.match?(text) ? new : nil

        def resolve_call
          <<~RUBY.chomp
            draw_card
            game.add_choice(Magic::Choice::ChooseColorBecomes.new(actor: #{THIS}))
          RUBY
        end
      end
    end
  end
end
