# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Mill three cards, then return an instant or sorcery card from your graveyard to your hand." (Inspiration from
      # Beyond). Not targeted: the card is picked from the whole graveyard (the milled cards included) after milling,
      # by a required `Choice::ReturnFromAmong`, which is skipped when there is nothing to return.
      class MillThenReturnFromGraveyard < Data.define(:amount, :card_types)
        include Effect

        LINE = /\AMill (?<amount>\d+|\w+) cards?, then return an? (?<types>[a-z]+(?: or [a-z]+)?) card from your graveyard to your hand\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(amount: Number.parse(m[:amount]), card_types: m[:types].downcase.split(" or ").map(&:capitalize))
        end

        def choice_base = "Magic::Choice::ReturnFromAmong"
        def choice_class_name = "ReturnChoice"
        def choice_prelude = "controller.mill(#{amount})"
        def choice_guard = "controller.graveyard.cards.any? { |card| #{check} }"

        def choice_args
          ["cards: controller.graveyard.cards", "filter: ->(card) { #{check} }", "required: true"]
        end

        private

        def check = card_types.map { "card.type?(#{_1.inspect})" }.join(" || ")
      end
    end
  end
end
