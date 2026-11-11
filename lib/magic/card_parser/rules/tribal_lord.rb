# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Other Elves you control get +1/+1." for any creature type. Without "Other" the source is buffed too
      # ("Merfolk you control get +1/+0."), and a leading "As long as <condition>," adds a `conditions` block
      # (Deepway Navigator).
      class TribalLord < Data.define(:creature_type, :power, :toughness, :other, :condition)
        include Rule

        LINE = %r{\A(?:As long as (?<condition>[^,]+), )?(?<other>Other )?(?<type>[A-Z][\w-]*) you control get (?<power>[+-]\d+)/(?<toughness>[+-]\d+)\.?\z}

        def self.parse(line)
          return unless (m = LINE.match(line))

          condition = Condition.parse(m[:condition]) or return if m[:condition]
          new(creature_type: CreatureType.singular(m[:type]), power: m[:power].to_i, toughness: m[:toughness].to_i,
              other: !m[:other].nil?, condition:)
        end

        def hook = :static_abilities
        def class_base_name = "PowerAndToughnessModification"

        def class_source(name)
          <<~RUBY
            class #{name} < Abilities::Static::PowerAndToughnessModification
              modify power: #{power}, toughness: #{toughness}
            #{targets}#{"  conditions { #{condition} }\n" if condition}end
          RUBY
        end

        private

        def targets
          return "  other_creatures #{creature_type.inspect}\n" if other && !condition

          except = other ? " - [source]" : ""
          "  applicable_targets { source.controller.creatures.by_type(#{creature_type.inspect})#{except} }\n"
        end
      end
    end
  end
end
