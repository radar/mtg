# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "That player loses 3 life, searches their library for a card, puts it into their hand, then shuffles."
      # (Mornsong Aria). The searching player is the one the trigger is about (`that_player`), not the controller of
      # the source, so the generated choice is chosen by that player and searches their own library. Declining or
      # an empty library still shuffles.
      class ThatPlayerLosesLifeAndTutors < Data.define(:amount)
        include Effect

        LINE = /\AThat player loses (?<amount>\d+|\w+) life, searches their library for a card, puts it into their hand, then shuffles\.?\z/i

        def self.parse(text)
          new(amount: Number.parse($~[:amount])) if LINE.match(text)
        end

        def definitions
          <<~RUBY
            class ThatPlayerSearchChoice < Magic::Choice
              attr_reader :player

              def initialize(actor:, player:)
                super(actor: actor)
                @player = player
              end

              def chooser = player

              def choices = player.library.to_a

              def resolve!(targets: [])
                Array(targets).first(1).each do |card|
                  raise ArgumentError, "\#{card.name} is not in \#{player.name}'s library" unless choices.include?(card)

                  card.move_to_hand!(player)
                end
                player.shuffle!
              end
            end
          RUBY
        end

        def resolve_call
          "lose_life that_player, #{amount}\ngame.add_choice(ThatPlayerSearchChoice.new(actor: actor, player: that_player))"
        end
      end
    end
  end
end
