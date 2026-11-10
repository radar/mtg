# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Gain control of all creatures target player controls." (Emrakul, the World Anew)
      class GainControlOfAllCreatures < Data.define(:who)
        include Effect

        LINE = /\AGain control of all creatures (?<who>target player|target opponent) controls\.?\z/i

        def self.parse(text)
          new(who: $~[:who].downcase) if LINE.match(text)
        end

        def target_choices = { "target player" => "game.players", "target opponent" => "game.opponents(controller)" }[who]

        def resolve_call
          "battlefield.creatures.select { _1.controller == target }.each { _1.controller = controller }"
        end
      end
    end
  end
end
