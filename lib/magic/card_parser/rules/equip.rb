# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Equip {2}{R}" or "Equip—Pay {E}{E}."
      class Equip < Data.define(:cost, :energy)
        include Rule

        LINE = /\AEquip (?<cost>(?:\{[^}]+\})+)\z/
        ENERGY_LINE = /\AEquip[—-]Pay (?<energy>(?:\{E\})+)\.?\z/

        def initialize(cost: nil, energy: nil) = super

        def self.parse(line)
          if (m = ENERGY_LINE.match(line))
            return new(energy: m[:energy].scan("{E}").size)
          end
          return unless (m = LINE.match(line))

          new(cost: ManaCost.parse(m[:cost]))
        end

        def dsl_lines
          return ["equip [Costs::PayEnergy.new(nil, amount: #{energy})]"] if energy

          ["equip [Costs::Mana.new(#{cost.map { |color, amount| "#{color}: #{amount}" }.join(', ')})]"]
        end
      end
    end
  end
end
