# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Return the exiled card to its owner's hand." (Ugin's Labyrinth) Returns every card the source exiled with
      # `Permanent#exile_with_this!` and forgets them.
      class ReturnExiledWithSourceToHand < Data.define
        include Effect

        LINE = /\AReturn the exiled card to its owner's hand\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call
          "source.exiled_cards.to_a.each do |card|\n  card.move_to_hand!\n  source.exiled_cards.delete(card)\nend"
        end
      end
    end
  end
end
