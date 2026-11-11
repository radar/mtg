# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "You lose the game." (Demonic Pact) -> controller.lose!
      class LoseTheGame < Data.define
        include Effect

        LINE = /\AYou lose the game\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call = "controller.lose!"
      end
    end
  end
end
