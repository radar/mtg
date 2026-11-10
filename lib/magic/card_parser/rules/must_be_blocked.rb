# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "~ must be blocked if able." -> `def must_be_blocked? = true`, which
      # Game::CombatPhase checks when blockers are declared.
      class MustBeBlocked < Data.define
        include Rule

        LINE = /\A~ must be blocked if able\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def body_source = "def must_be_blocked? = true\n"
      end
    end
  end
end
