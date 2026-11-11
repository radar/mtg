# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Whenever a player taps a basic land for mana, that player adds one mana of any type that land produced."
      # (Lavaleaper). Rides on the land's mana ability through `additional_mana`, like Mirari's Wake: the extra mana
      # copies what the land produced and goes to the land's controller.
      class BasicLandDoubleMana
        include Rule

        LINE = /\AWhenever a player taps a basic land for mana, that player adds one mana of any type that land produced\.?\z/i

        def self.parse(line)
          new if LINE.match(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "BasicLandDoubleMana"

        def class_source(name)
          <<~RUBY
            class #{name} < StaticAbility
              def additional_mana(source, mana)
                return unless source.land? && source.basic_land?

                source.controller.add_mana(**mana)
              end
            end
          RUBY
        end
      end
    end
  end
end
