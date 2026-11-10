# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Discard any number of cards, then investigate twice for each card discarded this way." (Tamiyo Meets the
      # Story Circle II). A `Choice::DiscardAnyNumber`, answered with `game.resolve_choice!(cards: [...])`
      # (or `game.skip_choice!` for none); each discarded card makes `per_card` Clue tokens.
      class DiscardAnyNumberThenInvestigate < Data.define(:per_card)
        include Effect

        LINE = /\ADiscard any number of cards, then investigate (?<times>once|twice|\w+ times) for each card discarded this way\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          times = m[:times].downcase
          new(per_card: times == "once" ? 1 : times == "twice" ? 2 : Number.parse(times.delete_suffix(" times")))
        end

        def resolve_call
          "game.choices.add(Magic::Choice::DiscardAnyNumber.new(actor: #{THIS}, token: Tokens::Clue, per_card: #{per_card})) if controller.hand.any?"
        end
      end
    end
  end
end
