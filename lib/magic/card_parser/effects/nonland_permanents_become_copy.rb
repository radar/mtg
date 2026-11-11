# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Each nonland permanent you control becomes a copy of target non-Aura permanent." (Mirrorform). The
      # copy effect doesn't end, so each permanent takes the target's `copiable_card` as its `copied_card`.
      class NonlandPermanentsBecomeCopy < Data.define
        include Effect

        LINE = /\AEach nonland permanent you control becomes a copy of target non-Aura permanent\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def target_choices = "battlefield.permanents.reject { _1.card.is_a?(Aura) }"

        def resolve_call
          "controller.permanents.nonland.each { _1.copied_card = target.copiable_card }"
        end
      end
    end
  end
end
