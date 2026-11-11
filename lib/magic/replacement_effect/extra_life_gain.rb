module Magic
  class ReplacementEffect
    # "If you would gain life, you gain that much life plus 1 instead." (Angel of Vitality, Leyline of Hope)
    class ExtraLifeGain < ReplacementEffect
      def applies?(effect)
        effect.target == receiver.controller && effect.life.positive?
      end

      def call(effect)
        Effects::GainLife.new(source: effect.source, target: effect.target, life: effect.life + 1)
      end
    end
  end
end
