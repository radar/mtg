# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Choose target creature with mana value 3 or less. If ~ was kicked, instead choose target creature. Exile the
      # chosen creature, then its controller gains life equal to its mana value." (Expel the Unworthy). The three
      # sentences are one effect: the kicker is paid before targets are chosen, so `target_choices` reads
      # `kicker_cost.paid?` to widen the legal targets.
      class ExileChosenCreatureGainLife < Data.define(:limit)
        include Effect

        LINE = /\AChoose target creature with mana value (?<limit>\d+) or less\. If (?:this spell|~) was kicked, instead choose target creature\. Exile the chosen creature, then its controller gains life equal to its mana value\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(limit: m[:limit].to_i)
        end

        def target_choices = "(kicker_cost.paid? ? battlefield.creatures : battlefield.creatures.select { _1.mana_value <= #{limit} })"

        def resolve_call
          "target_controller = target.controller\nlife = target.mana_value\nexile_target target\ntarget_controller.gain_life(life)"
        end
      end
    end
  end
end
