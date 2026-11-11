# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Each opponent exiles cards from the top of their library until they have exiled cards with total mana value 5 or
      # greater this way. Until end of turn, you may cast cards exiled this way without paying their mana costs." (Dream
      # Harvest.) `EffectList` joins the two sentences. Lands exiled this way can't be cast, so they get no permission.
      class OpponentsExileUntilTotalManaValueCastFree < Data.define(:total)
        include Effect

        LINE = /\AEach opponent exiles cards from the top of their library until they have exiled cards with total mana value (?<total>\d+) or greater this way\. Until end of turn, you may cast cards exiled this way without paying their mana costs\.?\z/i

        def self.parse(text)
          new(total: $~[:total].to_i) if LINE.match(text)
        end

        def resolve_call
          <<~RUBY.chomp
            game.opponents(controller).each do |opponent|
              exiled_value = 0
              while exiled_value < #{total} && (card = opponent.library.first)
                exile_target card
                exiled_value += card.mana_value
                game.play_permissions.grant_until_end_of_turn(card:, player: controller, free: true) unless card.land?
              end
            end
          RUBY
        end
      end
    end
  end
end
