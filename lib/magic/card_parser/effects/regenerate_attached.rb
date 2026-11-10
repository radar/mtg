# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Regenerate enchanted creature." / "Regenerate equipped creature." (an Aura's or Equipment's ability)
      class RegenerateAttached
        include Effect

        LINE = /\ARegenerate (?:enchanted|equipped) creature\.?\z/i

        def self.parse(text) = LINE.match?(text) ? new : nil

        def resolve_call = "#{Effect::THIS}.attached_to.regenerate!"
      end
    end
  end
end
