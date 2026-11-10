# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "You get {E}{E}{E}, then you may pay any amount of {E}." / "You get X {E}, then ...". The effects after it
      # ("~ deals that much damage to that permanent.") run once the amount is chosen, reading `energy_paid`.
      class GainEnergyThenPayAny < Data.define(:amount)
        include Effect

        LINE = /\AYou get (?:(?<symbols>(?:\{E\})+)|(?<x>X) \{E\}), then you may pay any amount of \{E\}\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(amount: m[:x] ? "value_for_x" : m[:symbols].scan("{E}").size)
        end

        def uses_x? = amount == "value_for_x"
        def choice_base = "Magic::Choice::PayAnyEnergyThen"
        def choice_class_name = "PayAnyEnergyChoice"
        def choice_prelude = "gain_energy #{amount}"
      end
    end
  end
end
