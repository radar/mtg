# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Return the exiled card to its owner's hand." (Ugin's Labyrinth) Returns every card the source exiled with
      # `Permanent#exile_with_this!` and forgets them. Also "Put the exiled card into its owner's hand." (Hoarding
      # Dragon's dies trigger, after "you may"): a card that has since left exile stays where it is.
      class ReturnExiledWithSourceToHand < Data.define
        include Effect

        LINE = /\A(?:Return the exiled card to|Put the exiled card into) its owner's hand\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call
          "#{THIS}.exiled_cards.to_a.each do |card|\n  card.move_to_hand! if card.zone&.exile?\n  #{THIS}.exiled_cards.delete(card)\nend"
        end
      end
    end
  end
end
