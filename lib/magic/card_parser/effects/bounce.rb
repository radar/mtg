# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Return target creature to its owner's hand." / "Return target nonland
      # permanent an opponent controls to its owner's hand." / "Return ~ to its owner's
      # hand." (Arcanis the Omnipotent: untargeted, the permanent itself).
      class Bounce < Data.define(:targets, :optional, :self_bounce)
        include Effect

        LINE = /\AReturn #{PermanentTarget::PATTERN} to its owner's hand\.?\z/i
        SELF = /\AReturn ~ to its owner's hand\.?\z/

        def self.parse(text)
          return new(targets: nil, optional: false, self_bounce: true) if SELF.match?(text)

          new(targets: PermanentTarget.choices($~), optional: PermanentTarget.optional?($~), self_bounce: false) if LINE.match(text)
        end

        def target_choices = targets
        def optional_target? = optional
        def resolve_call = self_bounce ? "bounce #{THIS}" : "bounce target"
      end
    end
  end
end
