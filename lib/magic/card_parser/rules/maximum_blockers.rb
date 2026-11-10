# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "~ can't be blocked by more than one creature." -> `def maximum_blockers = 1`, which
      # Game::CombatPhase checks as each blocker is declared.
      class MaximumBlockers < Data.define(:amount)
        include Rule

        LINE = /\A~ can't be blocked by more than (?<amount>one|two|three|\d+) creatures?\.?\z/i

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(amount: Number.parse(m[:amount].downcase))
        end

        def kinds = PERMANENT_KINDS
        def body_source = "def maximum_blockers = #{amount}\n"
      end
    end
  end
end
