# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Proliferate." -> `proliferate` (queues a Choice::Proliferate for the ability's controller).
      class Proliferate
        include Effect

        LINE = /\AProliferate\.?\z/i

        def self.parse(text)
          new if LINE.match(text)
        end

        def resolve_call = "proliferate"
      end
    end
  end
end
