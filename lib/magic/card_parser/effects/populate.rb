# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Populate." -> `populate` (queues a Choice::Populate for the ability's controller).
      class Populate
        include Effect

        LINE = /\APopulate\.?\z/i

        def self.parse(text)
          new if LINE.match(text)
        end

        def resolve_call = "populate"
      end
    end
  end
end
