# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "~ enters with an additional loyalty counter on him for each instant and sorcery spell you've cast this turn."
      # (Ral, Leyline Prodigy). Planeswalker faces answer `extra_entering_loyalty(permanent)` with the number of
      # matching spells their controller cast this turn.
      class AdditionalLoyaltyForSpellsCast < Data.define(:types)
        include Rule

        LINE = /\A~ enters with an additional loyalty counter on (?:him|her|them|it) for each (?<types>[\w-]+(?: and [\w-]+)?) spell you've cast this turn\.?\z/i

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(types: m[:types].downcase.split(" and "))
        end

        def kinds = %i[planeswalker]

        def body_source
          checks = types.map { "cast.spell.type?(#{_1.capitalize.inspect})" }.join(" || ")
          <<~RUBY
            def extra_entering_loyalty(permanent)
              permanent.game.current_turn.spells_cast.count do |cast|
                cast.player == permanent.controller && (#{checks})
              end
            end
          RUBY
        end
      end
    end
  end
end
