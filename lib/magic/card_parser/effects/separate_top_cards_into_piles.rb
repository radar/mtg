# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Look at the top five cards of your library and separate them into a face-down pile and a face-up pile. An
      # opponent chooses one of those piles. Put that pile into your hand and the other into your graveyard." (Curator
      # of Destinies): a `Choice::SeparateIntoPiles`, then the opponent's `OpponentChoosesPile`.
      class SeparateTopCardsIntoPiles < Data.define(:amount)
        include Effect

        LINE = /\ALook at the top (?<amount>\w+) cards of your library and separate them into a face-down pile and a face-up pile\. An opponent chooses one of those piles\. Put that pile into your hand and the other into your graveyard\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(amount: Number.parse(m[:amount]))
        end

        def choice_base = "Magic::Choice::SeparateIntoPiles"
        def choice_class_name = "SeparateChoice"
        def choice_args = ["amount: #{amount}"]
      end
    end
  end
end
