# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Exile enchanted creature." (an Aura's activated ability)
      class ExileAttached
        include Effect

        LINE = /\AExile (?:enchanted|equipped) creature\.?\z/i

        def self.parse(text) = LINE.match?(text) ? new : nil

        def resolve_call = "exile_target #{Effect::THIS}.attached_to"
      end
    end
  end
end
