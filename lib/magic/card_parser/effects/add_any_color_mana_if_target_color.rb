# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "If it's a green card, add one mana of any color." (Tamiyo, Inquisitive Student -3). Follows an effect that
      # targets a card ("Return target instant or sorcery card from your graveyard to your hand."), and reads the
      # color of that target. The mana is a `Choice::AddManaOfAnyColor`, asked only when the target has the color.
      class AddAnyColorManaIfTargetColor < Data.define(:color)
        include Effect

        LINE = /\AIf it's an? (?<color>#{Mana::COLORS.join('|')}) card, add one mana of any color\.?\z/i

        def self.parse(text)
          new(color: $~[:color].downcase) if LINE.match(text)
        end

        def choice_base = "Magic::Choice::AddManaOfAnyColor"
        def choice_class_name = "AddManaChoice"
        def choice_args = []
        def choice_guard = "target.colors.include?(:#{color})"
      end
    end
  end
end
