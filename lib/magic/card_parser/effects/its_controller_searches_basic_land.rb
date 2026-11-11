# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Its controller may search their library for a basic land card, put it onto the battlefield tapped, then
      # shuffle." (Sundering Eruption). Follows an effect that targets a permanent: the search belongs to that
      # permanent's controller, not the spell's. The destroyed permanent is the choice's actor, so the search runs
      # in its controller's library.
      #
      # "That land's controller may search their library for a basic land card, put it onto the battlefield, then
      # shuffle." (Demolition Field): the same, untapped.
      class ItsControllerSearchesBasicLand < Data.define(:tapped)
        include Effect

        LINE = /\A(?:Its|That (?:land|creature|permanent)'s) controller may search their library for a basic land card, put it onto the battlefield(?<tapped> tapped)?, then shuffle\.?\z/i

        def self.parse(text)
          new(tapped: !$~[:tapped].nil?) if LINE.match(text)
        end

        def resolve_call
          "game.search_library(target, find: :basic_lands, to: :battlefield, tapped: #{tapped}) if target.controller.library.basic_lands.any?"
        end
      end
    end
  end
end
