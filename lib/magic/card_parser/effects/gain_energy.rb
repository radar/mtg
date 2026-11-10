# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "You get {E}{E}." -> gain_energy 2
      class GainEnergy < Data.define(:amount)
        include Effect

        LINE = /\AYou get (?<symbols>(?:\{E\})+)\.?\z/i
        # "You get an amount of {E} equal to the number of creatures you control."
        EQUAL_TO = /\AYou get an amount of \{E\} equal to (?<what>.+?)\.?\z/i

        def self.parse(text)
          return new(amount: $~[:symbols].scan("{E}").size) if LINE.match(text)
          return unless (m = EQUAL_TO.match(text)) && (count = Count.parse(m[:what], this: THIS))

          new(amount: count)
        end

        def resolve_call = "gain_energy #{amount}"
      end
    end
  end
end
