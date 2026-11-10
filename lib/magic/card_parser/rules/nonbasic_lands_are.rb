# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Nonbasic lands are Islands." (Harbinger of the Seas, Blood Moon style): a `LandTypeSetting` static
      # ability. CR 305.7: the lands lose other land subtypes and abilities and gain the basic land's mana ability.
      class NonbasicLandsAre < Data.define(:land_type)
        include Rule

        LINE = /\ANonbasic lands are (?<type>Plains|Islands|Swamps|Mountains|Forests)\.?\z/i

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(land_type: m[:type].capitalize.delete_suffix("s"))
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "NonbasicLandsAre#{land_type}s"

        def class_source(name)
          <<~RUBY
            class #{name} < Abilities::Static::LandTypeSetting
              sets_land_type T::Lands::#{land_type}

              def applicable_targets = battlefield.lands.reject(&:basic_land?)
            end
          RUBY
        end
      end
    end
  end
end
