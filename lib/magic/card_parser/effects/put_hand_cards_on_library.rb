# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Put two cards from your hand on top of your library in any order." A player choice
      # (Magic::Choice::PutBackFromHand), so later effects run when it resolves.
      class PutHandCardsOnLibrary < Data.define(:amount)
        include Effect

        LINE = /\APut (?<amount>\d+|\w+) cards? from your hand on top of your library in any order\.?\z/i

        def self.parse(text)
          new(amount: Number.parse($~[:amount])) if LINE.match(text)
        end

        def choice_base = "Magic::Choice::PutBackFromHand"
        def choice_class_name = "PutBackChoice"
        def choice_args = "amount: #{amount}"
      end
    end
  end
end
