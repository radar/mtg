# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Create a 1/2 black Phyrexian Wurm artifact creature token with deathtouch and a 2/1 black Phyrexian Wurm
      # artifact creature token with lifelink." Two different tokens, each parsed by CreateToken. When they share
      # subtypes (so would share a constant name) the second one's constant is suffixed with its first keyword.
      class CreateTokenPair < Data.define(:first, :second)
        include Effect

        SPLIT = / and (?=an? \d+\/\d+ )/

        def self.parse(text)
          return unless text.match?(/\A[Cc]reate an? \d+\/\d+ /)

          parts = text.sub(/\.\z/, "").split(SPLIT)
          return unless parts.size == 2

          first = CreateToken.parse(parts.first) or return
          second = CreateToken.parse("Create #{parts.last}") or return
          return unless first.amount == 1 && second.amount == 1 && first.who.nil? && second.who.nil?

          new(first:, second: second.with(token_name: second_name(first, second)))
        end

        def self.second_name(first, second)
          return second.token_name if first.token_const != second.token_const

          "#{second.subtypes} #{second.keywords.first.to_s.capitalize}"
        end

        def resolve_call = [first.resolve_call, second.resolve_call].join("\n")
        def definitions = first.definitions + second.definitions
      end
    end
  end
end
