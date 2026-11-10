# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Mill four cards, then you may return a permanent card from among them to your hand."
      # The return is a player choice (Choice::ReturnFromAmong) over the milled cards, so the
      # effects after it run when that choice resolves.
      class MillThenReturn < Data.define(:amount, :card_type)
        include Effect

        LINE = /\AMill (?<amount>\d+|\w+) cards?(?:, then you may return|\. You may put) an? (?:(?<type>permanent|[a-z-]+) card|(?<x>card with \{X\} in its mana cost)) from among them (?:to|into) your hand\.?\z/i
        X_COST = "x_cost"

        def self.parse(text)
          return unless LINE.match(text)

          new(amount: Number.parse($~[:amount]), card_type: $~[:x] ? X_COST : $~[:type].downcase)
        end

        def choice_base = "Magic::Choice::ReturnFromAmong"
        def choice_class_name = "ReturnChoice"

        def choice_args
          check = case card_type
                  when "permanent" then "card.permanent?"
                  when X_COST then "card.cost.x.to_i.positive?"
                  else "card.type?(#{card_type.capitalize.inspect})"
                  end
          ["cards: controller.mill(#{amount})", "filter: ->(card) { #{check} }"]
        end
      end
    end
  end
end
