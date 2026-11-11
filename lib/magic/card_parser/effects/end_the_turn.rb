# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "End the turn." (Time Stop): `Game::Turn#end_the_turn!` exiles the stack (this spell included) and skips to the
      # cleanup step. Only instants and sorceries: the spell is exiled as it resolves.
      class EndTheTurn < Data.define
        include Effect

        LINE = /\AEnd the turn\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call = "game.current_turn.end_the_turn!(resolving: #{THIS})"
      end
    end
  end
end
