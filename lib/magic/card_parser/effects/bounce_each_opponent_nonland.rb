# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Return each nonland permanent you don't control to its owner's hand." (Ugin's Binding): not targeted.
      class BounceEachOpponentNonland
        include Effect

        LINE = /\AReturn each nonland permanent you don't control to its owner's hand\.?\z/i

        def self.parse(text)
          new if LINE.match(text)
        end

        def resolve_call
          "Magic::Permanent.move_together(battlefield.permanents.reject { _1.controller == controller || _1.land? }) { bounce _1 }"
        end
      end
    end
  end
end
