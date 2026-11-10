# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Target creature you control gets +2/+2 until end of turn. It fights up to one target creature you don't
      # control." (Bridgeworks Battle). A spell with two targets (`multi_target?`, `resolve!(targets:)`), chosen
      # on casting; the second may be left out ("up to one"), in which case the pump still happens. The pump is
      # applied first, so the fight uses the new power.
      class PumpThenFight < Data.define(:power, :toughness)
        include Effect

        LINE = %r{\ATarget creature you control gets (?<power>[+-]\d+)/(?<toughness>[+-]\d+) until end of turn\. It fights up to one target creature you don't control\.?\z}i

        def self.parse(text)
          new(power: $~[:power].to_i, toughness: $~[:toughness].to_i) if LINE.match(text)
        end

        def multi_target? = true
        def distinct_targets? = true
        def optional_target? = true
        # Lets EffectList#spell_source accept the optional second target on a spell.
        def max_targets = 2
        def target_choices = "[battlefield.controlled_by(controller).creatures, battlefield.not_controlled_by(controller).creatures]"

        def resolve_call
          "mine, other = targets\npump mine, #{power}, #{toughness}\nmine.fights!(other) if other"
        end
      end
    end
  end
end
