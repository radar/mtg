# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Target creature can't block this turn." (Brambleback Brute) / "Target creature an opponent controls
      # can't block this turn."
      class CantBlockTarget < Data.define(:reference)
        include Effect

        LINE = /\A#{PermanentTarget::REFERENCE} can't block this turn\.?\z/i

        def self.parse(text)
          new(reference: PermanentTarget.reference($~)) if LINE.match(text)
        end

        def target_choices = reference.choices
        def earlier_target? = reference.earlier_target?
        def resolve_call = "#{reference.object}.prevent_blocking!"
      end
    end
  end
end
