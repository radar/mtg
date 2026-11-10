# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Exile ~ from your graveyard." (Ugin's Binding, after "you may"): a card exiling itself from the graveyard,
      # from a trigger that works from the graveyard (`works_from_graveyard?`, which `Rules::Trigger` reads).
      # Does nothing if the card has already left the graveyard.
      class ExileThisFromGraveyard
        include Effect

        LINE = /\AExile ~ from your graveyard\.?\z/i

        def self.parse(text)
          new if LINE.match(text)
        end

        def works_from_graveyard? = true

        def resolve_call
          this = Effect::THIS
          "#{this}.exile! if #{this}.zone&.graveyard?"
        end
      end
    end
  end
end
