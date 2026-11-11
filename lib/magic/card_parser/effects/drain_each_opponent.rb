# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Each opponent loses X life. You gain life equal to the life lost this way." (Exsanguinate). X is the spell's X
      # (`value_for_x`) or a number; you gain what the opponents actually lost (none if a replacement stopped it).
      class DrainEachOpponent < Data.define(:amount)
        include Effect

        LINE = /\AEach opponent loses (?<amount>X|\d+|\w+) life\. You gain life equal to the life lost this way\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(amount: m[:amount] == "X" && !Number.x_bound? ? "value_for_x" : Number.parse(m[:amount]))
        end

        def uses_x? = amount == "value_for_x"

        def resolve_call
          <<~RUBY.chomp
            life_lost = game.opponents(controller).sum do |opponent|
              before = opponent.life
              lose_life opponent, #{amount}
              [before - opponent.life, 0].max
            end
            gain_life life_lost if life_lost.positive?
          RUBY
        end
      end
    end
  end
end
