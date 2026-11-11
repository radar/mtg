# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "The owner of target spell or creature puts it on their choice of the top or bottom of their library." (Swat
      # Away). The target is any spell on the stack (other than this one) or any creature; the owner gets a
      # `Choice::OwnerTopOrBottom`.
      #
      # "Target creature's owner puts it on their choice of the top or bottom of their library." (Uncharted Voyage) is
      # the same for a permanent target only (any `PermanentTarget` phrase).
      class OwnerPutsTargetOnLibrary < Data.define(:permanents)
        include Effect

        def initialize(permanents: nil) = super

        LINE = /\AThe owner of target spell or creature puts it on their choice of the top or bottom of their library\.?\z/i
        POSSESSIVE = /\A#{PermanentTarget::PATTERN}'s owner puts it on their choice of the top or bottom of their library\.?\z/i

        def self.parse(text)
          return new if LINE.match?(text)
          return unless (m = POSSESSIVE.match(text))
          return if PermanentTarget.optional?(m)

          new(permanents: PermanentTarget.choices(m))
        end

        def target_choices = permanents || "[*game.stack.spells.reject { |spell| spell.card == self }, *battlefield.creatures]"

        # A choice point, so effects after it ("Surveil 1.") run once the owner has picked.
        def choice_base = "Magic::Choice::OwnerTopOrBottom"
        def choice_class_name = "OwnerTopOrBottomChoice"
        def choice_args = "target: target"
      end
    end
  end
end
