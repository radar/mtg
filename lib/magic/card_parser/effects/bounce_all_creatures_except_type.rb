# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Return all non-Elemental creatures to their owners' hands." (Sunderflock): not targeted. The type is
      # optional ("Return all creatures to their owners' hands." is the same effect with no exception).
      # "Return all attacking creatures to their owner's hand." (Aetherize) bounces only attackers.
      class BounceAllCreaturesExceptType < Data.define(:excluded, :attacking)
        include Effect

        def initialize(excluded:, attacking: false) = super

        LINE = /\AReturn all (?<attacking>attacking )?(?:non-(?<excluded>[A-Z][a-z]+) )?creatures to their (?:owners' hands|owner's hand)\.?\z/

        def self.parse(text)
          new(excluded: $~[:excluded], attacking: !$~[:attacking].nil?) if LINE.match(text)
        end

        def resolve_call
          filter = attacking ? ".attacking" : ""
          filter += ".reject { _1.type?(#{excluded.inspect}) }" if excluded
          "Magic::Permanent.move_together(battlefield.creatures#{filter}) { bounce _1 }"
        end
      end
    end
  end
end
