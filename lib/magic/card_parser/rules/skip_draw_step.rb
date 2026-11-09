# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Skip your draw step." Marks the card (`skips_draw_step?`); `Player#skips_draw_step?` checks the
      # permanents its controller has.
      class SkipDrawStep < Data.define
        include Rule

        def self.parse(line)
          new if line.match?(/\ASkip your draw step\.?\z/)
        end

        def kinds = PERMANENT_KINDS
        def body_source = "def skips_draw_step? = true\n"
      end
    end
  end
end
