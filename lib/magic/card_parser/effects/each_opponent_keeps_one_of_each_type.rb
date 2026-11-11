# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Each opponent chooses a permanent they control of each permanent type and sacrifices the rest." (Liliana,
      # Dreadhorde General −9): a `Choice::KeepOneOfEachPermanentType` per opponent.
      class EachOpponentKeepsOneOfEachType < Data.define
        include Effect

        LINE = /\AEach opponent chooses a permanent they control of each permanent type and sacrifices the rest\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call
          "game.opponents(controller).each { game.choices.add(Magic::Choice::KeepOneOfEachPermanentType.new(actor: #{THIS}, player: _1)) }"
        end
      end
    end
  end
end
