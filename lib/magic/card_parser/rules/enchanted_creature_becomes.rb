# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Enchanted creature loses all abilities and has base power and toughness 1/1." /
      # "Enchanted creature loses all abilities and is a green Elk creature with base power and toughness 3/3."
      # An Aura's `Abilities::Static::CharacteristicSetting`.
      class EnchantedCreatureBecomes < Data.define(:color, :subtype, :power, :toughness)
        include Rule

        COLORS = %w[white blue black red green].freeze
        # "is a colorless Noggle with" (Noggle the Mind) has no "creature": it keeps its types and gains the subtype.
        LINE = /\AEnchanted creature loses all abilities and (?:has|is an? (?<color>#{COLORS.join('|')}) (?<subtype>[A-Z][\w-]*) creature with|is a (?<colorless>colorless) (?<noggle>[A-Z][\w-]*) with) base power and toughness (?<power>\d+)\/(?<toughness>\d+)\.?\z/

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(color: m[:colorless] ? :colorless : m[:color], subtype: m[:subtype] || m[:noggle], power: m[:power].to_i,
              toughness: m[:toughness].to_i)
        end

        def kinds = %i[aura]
        def hook = :static_abilities
        def class_base_name = "EnchantedCreatureTransformation"

        def class_source(name)
          lines = ["applies_to_target"]
          lines << "sets_types T::Creature, T::Creatures[#{subtype.inspect}]" if subtype
          lines << (color == :colorless ? "sets_colors" : "sets_colors :#{color}") if color
          lines << "sets_base_power_and_toughness #{power}, #{toughness}"
          lines << "loses_all_abilities"
          "class #{name} < Abilities::Static::CharacteristicSetting\n#{lines.map { "  #{_1}\n" }.join}end\n"
        end
      end
    end
  end
end
