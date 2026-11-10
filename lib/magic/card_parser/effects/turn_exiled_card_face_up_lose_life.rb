# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Turn the exiled card face up. If it's a creature card, you lose life equal to its mana value." (The Creation of
      # Avacyn, chapter II). Reads the card remembered by `SearchExileFaceDown` from the permanent's `state`.
      class TurnExiledCardFaceUpLoseLife < Data.define
        include Effect

        LINE = /\ATurn the exiled card face up\. If it's a creature card, you lose life equal to its mana value\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call
          <<~RUBY.chomp
            (card = #{THIS}.state[:face_down_exiled_card]
             lose_life(controller, card.mana_value) if card&.creature?)
          RUBY
        end
      end
    end
  end
end
