# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Emerge {5}{C}{U}" / "Emerge from artifact {5}{B}{B}": cast by sacrificing a permanent of that type
      # (`Actions::Cast#emerge`). The emerge cost is the card's alternative cost.
      class Emerge < Data.define(:cost, :from)
        include Rule

        LINE = /\AEmerge(?: from (?<from>artifact|creature))? (?<cost>(?:\{[^}]+\})+)\z/i

        def self.parse(line)
          new(cost: $~[:cost], from: ($~[:from] || "creature").capitalize) if LINE.match(line)
        end

        def kinds = %i[creature instant sorcery]

        def body_source
          hash = ManaCost.parse(cost).map { |color, amount| "#{color}: #{amount}" }.join(", ")
          "def alternative_cost = Costs::Mana.new(#{hash})\n\ndef emerge_from = #{from.inspect}\n"
        end
      end
    end
  end
end
