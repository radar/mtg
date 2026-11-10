# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Exile the top eight cards of your library. You may cast instant and sorcery spells from among them this turn
      # without paying their mana costs." Exiles the cards, then lets the controller cast the ones of the named types
      # for free until the end of the turn (`game.play_permissions`, `free: true`).
      class ExileTopCastFreeThisTurn < Data.define(:amount, :types)
        include Effect

        TYPES = /(?<types>instant|sorcery|creature|artifact|enchantment|planeswalker)(?: and (?<more>instant|sorcery|creature|artifact|enchantment|planeswalker))?/
        LINE = /\AExile the top (?<amount>\w+) cards of your library\. You may cast #{TYPES} spells from among them this turn without paying their mana costs\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(amount: Number.parse(m[:amount]), types: [m[:types], m[:more]].compact.map { _1.downcase.capitalize })
        end

        def resolve_call
          <<~RUBY.chomp
            controller.library.first(#{amount}).each do |card|
              exile_target card
              next unless #{types.inspect}.any? { card.type?(_1) }

              game.play_permissions.grant_until_end_of_turn(card:, player: controller, free: true)
            end
          RUBY
        end
      end
    end
  end
end
