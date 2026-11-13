# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Enchanted creature loses all abilities and has base power and toughness 1/1." /
      # "Enchanted creature loses all abilities and is a green Elk creature with base power and toughness 3/3."
      # An Aura's `Abilities::Static::CharacteristicSetting`.
      #
      # "Enchanted creature loses all abilities and is a green and white Citizen creature with base power and toughness
      # 1/1 named Legitimate Businessperson." (Witness Protection): two colours, and `sets_name`.
      class EnchantedCreatureBecomes < Data.define(:color, :subtype, :power, :toughness, :new_name)
        include Rule

        COLORS = %w[white blue black red green].freeze
        COLOR = "(?:#{COLORS.join('|')})".freeze
        # "is a colorless Noggle with" (Noggle the Mind) has no "creature": it keeps its types and gains the subtype.
        LINE = /\AEnchanted creature loses all abilities and (?:has|is an? (?<color>#{COLOR}(?: and #{COLOR})?) (?<subtype>[A-Z][\w-]*) creature with|is a (?<colorless>colorless) (?<noggle>[A-Z][\w-]*) with) base power and toughness (?<power>\d+)\/(?<toughness>\d+)(?: named (?<name>[A-Z][\w' ,-]*?))?\.?\z/

        def initialize(color:, subtype:, power:, toughness:, new_name: nil) = super

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(color: m[:colorless] ? :colorless : m[:color], subtype: m[:subtype] || m[:noggle], power: m[:power].to_i,
              toughness: m[:toughness].to_i, new_name: m[:name])
        end

        def kinds = %i[aura]
        def hook = :static_abilities
        def class_base_name = "EnchantedCreatureTransformation"

        def class_source(name)
          lines = ["applies_to_target"]
          lines << "sets_types T::Creature, T::Creatures[#{subtype.inspect}]" if subtype
          lines << (color == :colorless ? "sets_colors" : "sets_colors #{color.split(' and ').map { ":#{_1}" }.join(', ')}") if color
          lines << "sets_base_power_and_toughness #{power}, #{toughness}"
          lines << "sets_name #{new_name.inspect}" if new_name
          lines << "loses_all_abilities"
          "class #{name} < Abilities::Static::CharacteristicSetting\n#{lines.map { "  #{_1}\n" }.join}end\n"
        end
      end
    end
  end
end
