# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Target creature you control gets +2/+2 until end of turn. It fights up to one target creature you don't
      # control." (Bridgeworks Battle). A spell with two targets (`multi_target?`, `resolve!(targets:)`), chosen
      # on casting; the second may be left out ("up to one"), in which case the pump still happens. The pump is
      # applied first, so the fight uses the new power.
      #
      # "Target creature you control gets +X/+X until end of turn. Then it fights up to one target creature you
      # don't control." (Primal Might): X is the spell's X (`uses_x?`, `value_for_x`).
      class PumpThenFight < Data.define(:power, :toughness)
        include Effect

        AMOUNT = /[+-](?:\d+|X)/
        LINE = %r{\ATarget creature you control gets (?<power>#{AMOUNT})/(?<toughness>#{AMOUNT}) until end of turn\. (?:Then )?[Ii]t fights up to one target creature you don't control\.?\z}i

        def self.parse(text)
          new(power: amount($~[:power]), toughness: amount($~[:toughness])) if LINE.match(text)
        end

        def self.amount(text)
          return text.to_i unless text.end_with?("X")

          text.start_with?("-") ? "-value_for_x" : "value_for_x"
        end

        def uses_x? = [power, toughness].any?(String)
        def multi_target? = true
        def distinct_targets? = true
        def optional_target? = true
        # Lets EffectList#spell_source accept the optional second target on a spell.
        def max_targets = 2
        def target_choices = "[battlefield.controlled_by(controller).creatures, battlefield.not_controlled_by(controller).creatures]"

        def resolve_call
          "mine, other = targets\npump mine, #{power}, #{toughness} if mine\nmine&.fights!(other) if other"
        end
      end
    end
  end
end
