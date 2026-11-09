# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "It connives." / "~ connives 2." -> connive (the ability's source permanent draws, then discards).
      class Connive < Data.define(:amount)
        include Effect

        LINE = /\A(?:It|~) connives(?: (?<amount>\d+|\w+))?\.?\z/i

        def self.parse(text)
          return unless LINE.match(text)

          new(amount: $~[:amount] ? Number.parse($~[:amount]) : 1)
        end

        def resolve_call = amount == 1 ? "connive" : "connive(amount: #{amount})"
      end
    end
  end
end
