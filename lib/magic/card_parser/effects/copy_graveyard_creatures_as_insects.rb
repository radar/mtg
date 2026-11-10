# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "For each creature card in your graveyard, create a token that's a copy of it, except it's a 1/1 black and green
      # Insect." (Grist, Voracious Larva's −6). Each token is a copy with base 1/1, the creature type Insect (replacing
      # its types) and the colors black and green.
      class CopyGraveyardCreaturesAsInsects < Data.define
        include Effect

        LINE = /\AFor each creature card in your graveyard, create a token that's a copy of it, except it's a 1\/1 black and green Insect\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call
          <<~RUBY.chomp
            controller.graveyard.cards.select(&:creature?).each do |card|
              [*copy_as_token(card, base_power: 1, base_toughness: 1)].each do |token|
                token.become_creature_type!("Insect")
                token.change_colors!([:black, :green], until_eot: false)
              end
            end
          RUBY
        end
      end
    end
  end
end
