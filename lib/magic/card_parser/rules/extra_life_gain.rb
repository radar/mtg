# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "If you would gain life, you gain that much life plus 1 instead." (Angel of Vitality) ->
      # `ReplacementEffect::ExtraLifeGain` on `Effects::GainLife`.
      class ExtraLifeGain < Data.define
        include Rule

        LINE = /\AIf you would gain life, you gain that much life plus 1 instead\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def replacement_source = "{ Effects::GainLife => ReplacementEffect::ExtraLifeGain }"
      end
    end
  end
end
