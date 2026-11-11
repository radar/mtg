# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "If a spell or ability an opponent controls causes you to discard ~, put it onto the battlefield instead of
      # putting it into your graveyard." (Wilt-Leaf Liege) -> `def enters_when_discarded_by_opponent? = true`, which
      # `Card#discarded_by_opponent!` reads when a discard records an opponent as its cause.
      class DiscardedByOpponentEnters
        include Rule

        LINE = /\AIf a spell or ability an opponent controls causes you to discard ~, put it onto the battlefield instead of putting it into your graveyard\.?\z/i

        def self.parse(line) = LINE.match?(line) ? new : nil

        def kinds = PERMANENT_KINDS
        def body_source = "def enters_when_discarded_by_opponent? = true"
      end
    end
  end
end
