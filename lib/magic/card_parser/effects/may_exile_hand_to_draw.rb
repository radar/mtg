# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "You may exile your hand. If you do, draw three cards." A yes/no choice; yes exiles the whole hand, then draws.
      class MayExileHandToDraw < Data.define(:amount)
        include Effect

        NUMBERS = { "a" => 1, "one" => 1, "two" => 2, "three" => 3, "four" => 4, "five" => 5, "seven" => 7 }.freeze
        LINE = /\AYou may exile your hand\. If you do, draw (?<amount>#{NUMBERS.keys.join('|')}) cards?\.?\z/i

        def self.parse(text)
          new(amount: NUMBERS.fetch($~[:amount].downcase)) if LINE.match(text)
        end

        def definitions
          <<~RUBY
            class ExileHandChoice < Magic::Choice::May
              def resolve!
                controller.hand.cards.to_a.dup.each(&:exile!)
                draw_cards #{amount}
              end
            end
          RUBY
        end

        def resolve_call = "game.add_choice(ExileHandChoice.new(actor: #{THIS}))"
      end
    end
  end
end
