# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "You win the game." (Maze's End, after "If you control ..."): every opponent loses (rule 104.2a).
      class WinGame < Data.define
        include Effect

        LINE = /\AYou win the game\.?\z/

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call = "game.opponents(controller).each(&:lose!)"
      end
    end
  end
end
