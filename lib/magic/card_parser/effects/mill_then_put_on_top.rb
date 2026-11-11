# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Mill four cards, then you may put a creature or land card from among the milled cards on top of your library."
      # (Lluwen, Imperfect Naturalist). Like MillThenReturn, the pick is a player choice over the milled cards
      # (Choice::PutOnTopFromAmong), and the card goes back on top of the library rather than into hand.
      class MillThenPutOnTop < Data.define(:amount, :types)
        include Effect

        LINE = /\AMill (?<amount>\d+|\w+) cards?, then you may put an? (?<types>[a-z]+(?: or [a-z]+)?) card from among the (?:milled cards|cards milled this way|them) on top of your library\.?\z/i

        def self.parse(text)
          return unless LINE.match(text)

          new(amount: Number.parse($~[:amount]), types: $~[:types].downcase.split(" or "))
        end

        def choice_base = "Magic::Choice::PutOnTopFromAmong"
        def choice_class_name = "PutOnTopChoice"

        def choice_args
          check = types.map { |type| type == "permanent" ? "card.permanent?" : "card.type?(#{type.capitalize.inspect})" }.join(" || ")
          ["cards: controller.mill(#{amount})", "filter: ->(card) { #{check} }"]
        end
      end
    end
  end
end
