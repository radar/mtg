# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Manifest the top card of your library." (Guardian of the Forgotten). Rule 701.40: the top card goes onto the
      # battlefield face down as a 2/2 creature (`Game#manifest!`). Nothing happens with an empty library.
      class ManifestTopCard < Data.define
        include Effect

        LINE = /\AManifest the top card of your library\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call
          "(top = controller.library.first) && game.manifest!(top, controller: controller)"
        end
      end
    end
  end
end
