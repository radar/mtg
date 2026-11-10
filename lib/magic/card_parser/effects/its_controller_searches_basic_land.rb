# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Its controller may search their library for a basic land card, put it onto the battlefield tapped, then
      # shuffle." (Sundering Eruption). Follows an effect that targets a permanent: the search belongs to that
      # permanent's controller, not the spell's. The destroyed permanent is the choice's actor, so the search runs
      # in its controller's library.
      class ItsControllerSearchesBasicLand < Data.define
        include Effect

        LINE = /\AIts controller may search their library for a basic land card, put it onto the battlefield tapped, then shuffle\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call
          "game.search_library(target, find: :basic_lands, to: :battlefield, tapped: true) if target.controller.library.basic_lands.any?"
        end
      end
    end
  end
end
