# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "You may look at the top card of your library any time." Information only: the engine keeps no hidden
      # information per player (see ElvenChorus), so it generates nothing.
      class LookAtTopCard < Data.define
        include Rule

        LINE = /\AYou may look at the top card of your library any time\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end
      end
    end
  end
end
