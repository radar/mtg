# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Sacrifice ~." / "Sacrifice it." (in an ability of ~)
      # "Sacrifice it unless it escaped." keeps it only if it was cast with escape (Phlage).
      class SacrificeSelf < Data.define(:unless_escaped)
        include Effect

        LINE = /\ASacrifice (?:~|it)(?<escaped> unless it escaped)?\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(unless_escaped: !m[:escaped].nil?)
        end

        def resolve_call
          unless_escaped ? "sacrifice #{THIS} unless #{THIS}.card.escaped?" : "sacrifice #{THIS}"
        end
      end
    end
  end
end
