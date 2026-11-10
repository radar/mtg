# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Madness {1}{R}" / "Madness—Pay six {C}.": `Card#discard!` exiles the discarded card and `Choice::Madness` lets its
      # owner cast it for `madness_cost` (a mana hash).
      class Madness < Data.define(:cost)
        include Rule

        LINE = /\AMadness(?:\s|—|-+)(?:(?<cost>(?:\{[^}]+\})+)|Pay (?<count>\w+) (?<symbol>\{[WUBRGC]\}))\.?\z/i

        def self.parse(line)
          return unless (m = LINE.match(line))

          cost = m[:cost] ? ManaCost.parse(m[:cost]) : ManaCost.parse(m[:symbol] * Number.parse(m[:count]))
          new(cost:)
        end

        def kinds = %i[creature instant sorcery enchantment artifact]

        def body_source
          "def madness_cost = { #{cost.map { |color, amount| "#{color}: #{amount}" }.join(', ')} }\n"
        end
      end
    end
  end
end
