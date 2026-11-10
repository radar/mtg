# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # Deck construction only, so these generate nothing:
      # "A deck can have any number of cards named ~." (Hare Apparent), "~ can be your commander.",
      # "Choose a Background", "Doctor's companion", "Friends forever", "Partner—Survivors"
      # and "Companion — <deck condition>".
      class DeckBuildingNote < Data.define
        include Rule

        LINE = /\A(?:A deck can have any number of cards named ~|~ can be your commander|Choose a Background|Doctor's companion|Friends forever|Partner\s?[—-]\s?[^.]+|Companion\s?[—-]\s?.+)\.?\z/

        def self.parse(line)
          new if LINE.match?(line)
        end
      end
    end
  end
end
