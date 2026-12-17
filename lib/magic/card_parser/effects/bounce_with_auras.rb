# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Return another target permanent you control and all Auras you control attached to it to their owner's hand."
      # (Essence Reliquary). The Auras go first, then the target.
      class BounceWithAuras < Data.define(:targets, :optional)
        include Effect

        LINE = /\AReturn #{PermanentTarget::PATTERN} and all Auras you control attached to it to their owners?'s? hands?\.?\z/i

        def self.parse(text)
          new(targets: PermanentTarget.choices($~), optional: PermanentTarget.optional?($~)) if LINE.match(text)
        end

        def target_choices = targets
        def optional_target? = optional

        def resolve_call
          "Magic::Permanent.move_together([*target.attachments.select { _1.controller == controller && _1.card.is_a?(Magic::Cards::Aura) }, target]) { bounce(_1) }"
        end
      end
    end
  end
end
