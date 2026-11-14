# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # A Class enchantment's level line: "{1}{G}: Level 2". The card's lines merge into one rule whose
      # `level_costs 2 => "{1}{G}", 3 => "{3}{G}"` line the generator writes (ClassEnchantment's LevelUp ability, activated only as a sorcery
      # and only from the level before). The lines after a level line are that level's section: CardParser tags
      # the rules parsed from them with the level (Result#levels) and the generator lists their classes in
      # `level_abilities`, so any trigger, static or activated ability rule works inside a section.
      class ClassLevel < Data.define(:costs)
        include Rule

        LINE = /\A(?<cost>(?:\{[^}]+\})+): Level (?<level>\d+)\z/

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(costs: { m[:level].to_i => m[:cost] })
        end

        def self.merge(rules)
          costs = rules.map(&:costs).reduce(:merge)
          raise ParseError, "Class levels must run 2, 3... without gaps: #{costs.keys.inspect}" if costs.keys != (2..costs.size + 1).to_a

          [new(costs:)]
        end

        def level = costs.keys.first

        def kinds = %i[class]

        # CardGenerator#class_enchantment_body puts this after `cost`, like the hand-written Classes.
        def level_costs_line
          "level_costs #{costs.map { |level, cost| "#{level} => #{cost.inspect}" }.join(', ')}"
        end
      end
    end
  end
end
