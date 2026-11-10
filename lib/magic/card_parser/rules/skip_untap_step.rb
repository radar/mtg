# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "~ doesn't untap during your untap step." Marks the card (`skips_untap_step?`), which
      # `Permanent#untap_during_untap_step` checks.
      class SkipUntapStep < Data.define
        include Rule

        def self.parse(line)
          new if line.match?(/\A(?:~|This creature|This artifact|This land) doesn't untap during your untap step\.?\z/i)
        end

        def kinds = PERMANENT_KINDS
        def body_source = "def skips_untap_step?(_permanent) = true\n"
      end
    end
  end
end
