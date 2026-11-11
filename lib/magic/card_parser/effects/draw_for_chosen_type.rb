# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Choose a creature type. Draw a card for each permanent you control of that type." (Harmonized Crescendo)
      class DrawForChosenType
        include Effect

        LINE = /\AChoose a creature type\. Draw a card for each permanent you control of that type\.?\z/i

        def self.parse(text)
          new if LINE.match(text)
        end

        def choice_base = "Magic::Choice::DrawForChosenType"
        def choice_class_name = "DrawForTypeChoice"
        def choice_args = nil
      end
    end
  end
end
