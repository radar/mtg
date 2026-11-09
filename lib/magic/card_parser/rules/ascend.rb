# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Ascend" -> nothing to generate: the city's blessing is tracked by the engine (Player#citys_blessing?).
      class Ascend < Data.define
        include Rule

        def self.parse(line)
          new if line.match?(/\AAscend\.?\z/i)
        end
      end
    end
  end
end
