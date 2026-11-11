# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Target opponent exiles two cards from their hand." (Perfect Intimidation). The opponent picks the cards
      # (`Choice::ExileFromHand`), at most as many as they hold.
      class OpponentExilesFromHand < Data.define(:amount)
        include Effect

        LINE = /\ATarget opponent exiles (?<amount>\d+|\w+) cards? from their hand\.?\z/i

        def self.parse(text)
          new(amount: Number.parse($~[:amount])) if LINE.match(text)
        end

        def target_choices = "game.opponents(controller)"

        def resolve_call
          <<~RUBY.chomp
            amount = [#{amount}, target.hand.count].min
            game.add_choice(Magic::Choice::ExileFromHand.new(player: target, actor: #{Effect::THIS}, amount:)) if amount.positive?
          RUBY
        end
      end
    end
  end
end
