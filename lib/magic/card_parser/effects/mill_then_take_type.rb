# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Target player mills five cards, then puts each Goblin card milled this way into their hand." (Grub's
      # Command, a mode). No choice: every milled card of the type moves from the graveyard to its owner's hand.
      class MillThenTakeType < Data.define(:amount, :card_type)
        include Effect

        LINE = /\ATarget player mills (?<amount>\d+|\w+) cards?, then puts each (?<type>[A-Z][a-z-]+) card milled this way into their hand\.?\z/

        def self.parse(text)
          new(amount: Number.parse($~[:amount]), card_type: $~[:type]) if LINE.match(text)
        end

        def target_choices = "game.players"

        def resolve_call
          <<~RUBY.chomp
            target.mill(#{amount}).each { |card| card.move_to_hand! if card.type?(#{card_type.inspect}) }
          RUBY
        end
      end
    end
  end
end
