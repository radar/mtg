# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Remove any number of counters from target creature you control." (Rhys, the Evermore). A
      # `Choice::RemoveAnyCounters`, answered with `game.resolve_choice!(counters: { Counters::Plus1Plus1 => 1 })`
      # (or `game.skip_choice!` for none).
      class RemoveAnyCountersFromTarget < Data.define(:reference)
        include Effect

        LINE = /\ARemove any number of counters from #{PermanentTarget::REFERENCE}\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(reference: PermanentTarget.reference(m))
        end

        def target_choices = reference.choices
        def earlier_target? = reference.earlier_target?

        def resolve_call
          "game.choices.add(Magic::Choice::RemoveAnyCounters.new(actor: #{THIS}, target: #{reference.object})) if #{reference.object}.counters.any?"
        end
      end
    end
  end
end
