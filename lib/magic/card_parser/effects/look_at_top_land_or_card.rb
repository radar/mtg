# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Look at the top four cards of your library. You may put a land card from among them onto
      # the battlefield tapped. If you don't, put a card from among them into your hand. Put the
      # rest on the bottom of your library in a random order." One player choice
      # (Choice::LookAtTopLandOrCard): a land goes onto the battlefield, any other pick goes to hand.
      class LookAtTopLandOrCard < Data.define(:amount)
        include Effect

        LINE = /\A[Ll]ook at the top (?<amount>\d+|\w+) cards of your library\. You may put a land card from among them onto the battlefield tapped\. If you don't, put a card from among them into your hand\. Put the rest on the bottom of your library in a random order\.?\z/

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(amount: Number.parse(m[:amount]))
        end

        def choice_base = "Magic::Choice::LookAtTopLandOrCard"
        def choice_class_name = "LookLandChoice"
        def choice_args = ["amount: #{amount}"]
      end
    end
  end
end
