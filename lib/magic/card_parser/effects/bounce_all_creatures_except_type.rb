# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Return all non-Elemental creatures to their owners' hands." (Sunderflock): not targeted. The type is
      # optional ("Return all creatures to their owners' hands." is the same effect with no exception).
      class BounceAllCreaturesExceptType < Data.define(:excluded)
        include Effect

        LINE = /\AReturn all (?:non-(?<excluded>[A-Z][a-z]+) )?creatures to their owners' hands\.?\z/

        def self.parse(text)
          new(excluded: $~[:excluded]) if LINE.match(text)
        end

        def resolve_call
          filter = excluded ? ".reject { _1.type?(#{excluded.inspect}) }" : ""
          "battlefield.creatures#{filter}.each { bounce _1 }"
        end
      end
    end
  end
end
