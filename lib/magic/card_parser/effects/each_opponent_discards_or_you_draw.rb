# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Each opponent discards a card. For each opponent who can't, you draw a card." An opponent with cards in hand
      # gets a discard choice; one with an empty hand makes the controller draw.
      class EachOpponentDiscardsOrYouDraw < Data.define
        include Effect

        LINE = /\AEach opponent discards a card\. For each opponent who can't, you draw a card\.?\z/i

        def self.parse(text)
          new if LINE.match(text)
        end

        def resolve_call
          <<~RUBY.chomp
            game.opponents(controller).each do |opponent|
              if opponent.hand.any?
                game.add_choice(Magic::Choice::Discard.new(player: opponent))
              else
                draw_card
              end
            end
          RUBY
        end
      end
    end
  end
end
