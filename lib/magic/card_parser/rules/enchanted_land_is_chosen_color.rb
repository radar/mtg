# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Enchanted land is the chosen color." The Aura's static `CharacteristicSetting` sets the land's colors to
      # the color stored by `Rules::ChooseColor`; until a color is chosen it changes nothing.
      class EnchantedLandIsChosenColor
        include Rule

        LINE = /\AEnchanted land is the chosen color\.?\z/i

        def self.parse(line) = LINE.match?(line) ? new : nil

        def kinds = %i[aura]
        def hook = :static_abilities
        def class_base_name = "EnchantedLandChosenColor"

        def class_source(name)
          <<~RUBY
            class #{name} < Abilities::Static::CharacteristicSetting
              applies_to_target

              def set_colors = source.card.chosen_color ? [source.card.chosen_color] : nil
            end
          RUBY
        end
      end
    end
  end
end
