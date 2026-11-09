# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "You may sacrifice a nontoken blue creature rather than pay this spell's mana cost." (the Flare cycle)
      class SacrificeAlternativeCost < Data.define(:color)
        include Rule

        LINE = /\AYou may sacrifice a nontoken (?<color>white|blue|black|red|green) creature rather than pay (?:~|this spell)'s mana cost\.?\z/i

        def self.parse(line)
          new(color: $~[:color].downcase) if LINE.match(line)
        end

        def kinds = %i[instant sorcery creature]
        def body_source = "def alternative_cost = Costs::SacrificeCreatureAlternativeCost.new(color: :#{color})\n"
      end
    end
  end
end
