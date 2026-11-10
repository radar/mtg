# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Other creatures have base power and toughness 2/2 and are Bears in addition to their other types." (Kudo, King
      # Among Bears): two static abilities over every other creature on the battlefield.
      class OtherCreaturesBaseStats < Data.define(:power, :toughness, :creature_type)
        include Rule

        LINE = %r{\AOther creatures have base power and toughness (?<power>\d+)/(?<toughness>\d+) and are (?<type>[A-Z]\w*) in addition to their other types\.?\z}

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(power: m[:power].to_i, toughness: m[:toughness].to_i, creature_type: CreatureType.singular(m[:type]))
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "OtherCreaturesBaseStats"

        def hook_names(name) = [name, "#{name}Types"]

        def class_source(name)
          <<~RUBY
            class #{name} < Abilities::Static::CharacteristicSetting
              sets_base_power_and_toughness #{power}, #{toughness}

              def applicable_targets = battlefield.creatures.to_a - [source]
            end

            class #{name}Types < Abilities::Static::TypeGrant
              type_grants #{creature_type.inspect}

              def applicable_targets = battlefield.creatures.to_a - [source]
            end
          RUBY
        end
      end
    end
  end
end
