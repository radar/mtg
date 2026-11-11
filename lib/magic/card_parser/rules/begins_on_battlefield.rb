# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "If ~ is in your opening hand, you may begin the game with it on the battlefield." (the Leylines, Leyline
      # Axe) -> the `begins_on_battlefield` macro; `Game#offer_opening_hand_cards!` asks with `Choice::BeginOnBattlefield`.
      class BeginsOnBattlefield < Data.define
        include Rule

        LINE = /\AIf (?:~|this card) is in your opening hand, you may begin the game with it on the battlefield\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def dsl_lines = ["begins_on_battlefield"]
      end
    end
  end
end
