# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Exert ~" (Hydra Trainer's "You may exert ~ as it attacks" once rewritten to an attack trigger): the creature
      # won't untap during its controller's next untap step.
      class Exert < Data.define
        include Effect

        LINE = /\AExert ~\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call = "#{Effect::THIS}.cannot_untap_next_turn!"
      end
    end
  end
end
