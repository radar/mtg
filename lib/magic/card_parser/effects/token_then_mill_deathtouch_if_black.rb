# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Create a 1/1 black and green Insect creature token, then mill two cards. Put a deathtouch counter on the token
      # if a black card was milled this way." (Grist, Voracious Larva's +1). The sentences are one effect (`SPAN` keeps
      # them together in EffectList): create the token, mill, then add the counter to the new token when any milled
      # card is black.
      class TokenThenMillDeathtouchIfBlack < Data.define(:token, :amount)
        include Effect

        NUMBERS = { "one" => 1, "two" => 2, "three" => 3, "four" => 4 }.freeze
        SPAN = /(?<create>Create [^.]+?), then mill (?<amount>one|two|three|four) cards?\. Put a deathtouch counter on the token if a black card was milled this way\./i
        LINE = /\A#{SPAN}\z/

        def self.parse(text)
          return unless (m = LINE.match(text))

          token = CreateToken.parse("#{m[:create]}.") or return
          new(token:, amount: NUMBERS.fetch(m[:amount].downcase))
        end

        def definitions = token.definitions

        def resolve_call
          <<~RUBY.chomp
            tokens = [*#{token.resolve_call}]
            milled = controller.mill(#{amount})
            if milled.any? { _1.colors.include?(:black) }
              tokens.each { add_counter Counters::Deathtouch, to: _1 }
            end
          RUBY
        end
      end
    end
  end
end
