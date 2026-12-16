# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Target creature you control gets +1/+0 until end of turn. It deals damage equal to its power to up to one
      # target creature an opponent controls." (Assert Perfection). Shaped like PumpThenFight: two targets
      # (`multi_target?`, `resolve!(targets:)`), the second may be left out, and the pump is applied first so the
      # bite uses the new power. One-way, unlike a fight.
      class PumpThenBite < Data.define(:power, :toughness)
        include Effect

        LINE = %r{\ATarget creature you control gets (?<power>[+-]\d+)/(?<toughness>[+-]\d+) until end of turn\. It deals damage equal to its power to up to one target creature an opponent controls\.?\z}i

        def self.parse(text)
          new(power: $~[:power].to_i, toughness: $~[:toughness].to_i) if LINE.match(text)
        end

        def multi_target? = true
        def distinct_targets? = false
        def optional_target? = true
        # Lets EffectList#spell_source accept the optional second target on a spell.
        def max_targets = 2
        def target_choices = "[battlefield.controlled_by(controller).creatures, battlefield.not_controlled_by(controller).creatures]"

        def resolve_call
          "mine, other = targets\npump mine, #{power}, #{toughness} if mine\nmine&.bite!(other) if other"
        end
      end
    end
  end
end
