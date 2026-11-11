# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Counter all spells your opponents control and all abilities your opponents control. Create a 1/1 blue and
      # black Faerie creature token with flying for each spell and ability countered this way." (Glen Elendra's
      # Answer.) A spell that can't be countered isn't countered, so it adds nothing to the token count.
      class CounterAllOpponentSpellsAndAbilities < Data.define(:token)
        include Effect

        LINE = /\ACounter all spells your opponents control and all abilities your opponents control\. (?<create>Create .+?) for each spell and ability countered this way\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          token = CreateToken.parse(m[:create]) or return
          new(token:) if token.amount == 1 && token.who.nil?
        end

        def definitions = token.definitions

        def resolve_call
          <<~RUBY
            opponents = game.opponents(controller)
            spells = game.stack.spells.select { opponents.include?(_1.player) && _1.card.can_be_countered? }
            abilities = game.stack.abilities.select { opponents.include?(_1.respond_to?(:player) ? _1.player : _1.controller) }
            spells.each { counter_spell(_1) }
            abilities.each { counter_ability(_1) }
            countered = spells.count + abilities.count
            create_token(token: #{token.token_const}, amount: countered) if countered.positive?
          RUBY
        end
      end
    end
  end
end
