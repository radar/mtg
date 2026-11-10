# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Exile the top two cards of your library. You may play them until the end of your next turn." (Ral and the
      # Implicit Maze.) `EffectList` rewrites the two sentences into "exile the top two cards of your library,
      # playable until the end of your next turn", which this reads.
      class ExileTopPlayUntilNextTurn < Data.define(:amount)
        include Effect

        LINE = /\AExile the top (?<amount>\w+) cards of your library, playable until the end of your next turn\.?\z/i

        def self.parse(text)
          new(amount: Number.parse($~[:amount])) if LINE.match(text)
        end

        def resolve_call
          <<~RUBY.chomp
            controller.library.first(#{amount}).to_a.each do |card|
              exile_target card
              game.play_permissions.grant_until_end_of_next_turn(card:, player: controller)
            end
          RUBY
        end
      end
    end
  end
end
