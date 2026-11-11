# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "An opponent gains control of ~." (Wishclaw Talisman): for good. Games are two-player, so it is the opponent.
      class OpponentGainsControlOfThis < Data.define
        include Effect

        LINE = /\AAn opponent gains control of ~\.?\z/

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call
          "#{THIS}.controller = game.opponents(controller).first"
        end
      end
    end
  end
end
