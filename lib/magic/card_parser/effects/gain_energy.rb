# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "You get {E}{E}." -> gain_energy 2
      class GainEnergy < Data.define(:amount)
        include Effect

        LINE = /\AYou get (?<symbols>(?:\{E\})+)\.?\z/i

        def self.parse(text)
          new(amount: $~[:symbols].scan("{E}").size) if LINE.match(text)
        end

        def resolve_call = "gain_energy #{amount}"
      end
    end
  end
end
