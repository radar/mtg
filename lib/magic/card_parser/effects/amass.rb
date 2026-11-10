# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Amass Zombies 3." / "amass Orcs 1." -> `Magic::Amass.call`: put counters on your Army
      # (making a 0/0 Army token of that type first if you have none).
      class Amass < Data.define(:subtype, :amount)
        include Effect

        LINE = /\Aamass (?<subtype>[A-Z]\w*?)s (?<amount>\d+)\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))
          return unless Magic::Amass::TOKENS.key?(m[:subtype].capitalize)

          new(subtype: m[:subtype].capitalize, amount: m[:amount].to_i)
        end

        def resolve_call = "Magic::Amass.call(source: #{Effect::THIS}, controller: controller, amount: #{amount}, subtype: #{subtype.inspect})"
      end
    end
  end
end
