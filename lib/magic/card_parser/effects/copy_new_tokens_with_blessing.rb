# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Then if you have the city's blessing, for each token you control that entered this turn, create a token
      # that's a copy of it." (Ocelot Pride, after creating a token).
      class CopyNewTokensWithBlessing
        include Effect

        LINE = /\A(?:Then )?if you have the city's blessing, for each token you control that entered this turn, create a token that's a copy of it\.?\z/i

        def self.parse(text) = LINE.match?(text) ? new : nil

        def resolve_call
          <<~RUBY.chomp
            game.settle!
            if controller.citys_blessing?
              turn = game.current_turn.number
              controller.permanents.select { _1.token? && _1.controlled_since_turn == turn }.each do |token|
                Permanent.token_copy(game: game, owner: controller, card: token.copiable_card)
              end
            end
          RUBY
        end
      end
    end
  end
end
