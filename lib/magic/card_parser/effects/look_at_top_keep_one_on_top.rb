# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Look at the top three cards of your library. You may put one of those cards back on top of your library. Put
      # the rest into your graveyard." (Gutless Plunderer): a `Choice::LookAtTopKeepOneOnTop`.
      class LookAtTopKeepOneOnTop < Data.define(:amount)
        include Effect

        LINE = /\ALook at the top (?<amount>\w+) cards of your library\. You may put one of (?:those cards|them) back on top of your library\. Put the rest into your graveyard\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(amount: Number.parse(m[:amount]))
        end

        def choice_base = "Magic::Choice::LookAtTopKeepOneOnTop"
        def choice_class_name = "LookAtTopChoice"
        def choice_args = ["amount: #{amount}"]
      end
    end
  end
end
