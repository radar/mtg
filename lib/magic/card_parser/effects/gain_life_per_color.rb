# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "You gain 1 life for each of its colors." after an effect that targeted a permanent ("Destroy target
      # creature or planeswalker."). The colors are read from the earlier target, which keeps them after it dies.
      class GainLifePerColor < Data.define(:amount)
        include Effect

        LINE = /\AYou gain (?<amount>\d+|\w+) life for each of its colors\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(amount: Number.parse(m[:amount]))
        end

        def earlier_target? = true
        def resolve_call = "gain_life(#{amount} * target.colors.count)"
      end
    end
  end
end
