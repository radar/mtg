# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Whenever enchanted land is tapped for mana, its controller adds an additional one mana of the chosen
      # color." Rides on the land's mana ability through `additional_mana` (like `BasicLandDoubleMana`). The color
      # comes from `Rules::ChooseColor`.
      class EnchantedLandExtraChosenMana
        include Rule

        LINE = /\AWhenever enchanted land is tapped for mana, its controller adds an additional (?:one )?mana of the chosen color\.?\z/i

        def self.parse(line) = LINE.match?(line) ? new : nil

        def kinds = %i[aura]
        def hook = :static_abilities
        def class_base_name = "EnchantedLandExtraChosenMana"

        def class_source(name)
          <<~RUBY
            class #{name} < StaticAbility
              def additional_mana(land, _mana)
                return unless land == @source.attached_to && @source.card.chosen_color

                land.controller.add_mana(@source.card.chosen_color => 1)
              end
            end
          RUBY
        end
      end
    end
  end
end
