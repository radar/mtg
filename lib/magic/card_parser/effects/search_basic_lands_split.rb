# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Search your library for up to two basic land cards, reveal those cards, put one onto the battlefield tapped and
      # the other into your hand, then shuffle." Two searches: the first land enters tapped, the second goes to hand.
      class SearchBasicLandsSplit < Data.define
        include Effect

        LINE = /\ASearch your library for up to two basic land cards, reveal those cards, put one onto the battlefield tapped and the other into your hand, then shuffle\.?\z/i

        def self.parse(text)
          new if LINE.match(text)
        end

        def resolve_call
          <<~RUBY.chomp
            game.search_library(#{Effect::THIS}, find: :basic_lands, to: :battlefield, tapped: true, reveal: true)
            game.search_library(#{Effect::THIS}, find: :basic_lands, to: :hand, reveal: true)
          RUBY
        end
      end
    end
  end
end
