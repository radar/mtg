# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Look at the top card of your library. If it's a creature card, you may reveal it and put it into your hand.
      # If you don't put the card into your hand, you may put it into your graveyard." (Territory Culler). A player
      # choice (Choice::LookAtTopCardToHandOrGraveyard): resolve with target: for the hand, to_graveyard: true for the
      # graveyard, or skip to leave the card on top.
      class LookAtTopCardToHandOrGraveyard < Data.define(:type)
        include Effect

        LINE = /\A[Ll]ook at the top card of your library\. If it's an? (?<type>[A-Za-z]+) card, you may reveal it and put it into your hand\. If you don't put the card into your hand, you may put it into your graveyard\.?\z/

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(type: m[:type].capitalize)
        end

        def choice_base = "Magic::Choice::LookAtTopCardToHandOrGraveyard"
        def choice_class_name = "LookTopChoice"
        def choice_args = ["filter: ->(card) { card.any_type?(#{type.inspect}) }"]
      end
    end
  end
end
