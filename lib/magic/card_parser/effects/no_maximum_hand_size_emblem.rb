# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # `You get an emblem with "You have no maximum hand size."` (Tamiyo, Inquisitive Student -7).
      class NoMaximumHandSizeEmblem < Data.define
        include Effect

        LINE = /\AYou get an emblem with "You have no maximum hand size\."\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def definitions
          <<~RUBY
            class NoMaximumHandSizeEmblem < Magic::Emblem
              def no_maximum_hand_size? = true
            end
          RUBY
        end

        def resolve_call = "game.add_emblem(NoMaximumHandSizeEmblem.new(game: game, owner: controller))"
      end
    end
  end
end
