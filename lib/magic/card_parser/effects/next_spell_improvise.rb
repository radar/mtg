# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "The next spell you cast this turn has improvise." (Archway of Innovation): `Player#grant_next_spell_improvise!`.
      class NextSpellImprovise < Data.define
        include Effect

        LINE = /\AThe next spell you cast this turn has improvise\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call = "controller.grant_next_spell_improvise!"
      end
    end
  end
end
