# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Up to one other target creature loses all abilities." / "That creature loses all abilities." (Abigale,
      # Eloquent First-Year). No duration, so it lasts.
      class TargetLosesAllAbilities < Data.define(:reference)
        include Effect

        LINE = /\A#{PermanentTarget::REFERENCE} loses all abilities\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(reference: PermanentTarget.reference(m))
        end

        def target_choices = reference.choices
        def optional_target? = reference.optional
        def earlier_target? = reference.earlier_target?
        def resolve_call = "#{reference.object}.lose_all_abilities!"
      end
    end
  end
end
