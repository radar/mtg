# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Counter that spell." In a spell-cast trigger, "that spell" is the spell that was just cast (`spell`).
      class CounterThatSpell < Data.define
        include Effect

        LINE = /\ACounter that spell\.?\z/i

        def self.parse(text)
          new if LINE.match(text)
        end

        def resolve_call
          "cast = game.stack.spells.find { _1.card == spell }\ncounter_spell(cast) if cast"
        end
      end
    end
  end
end
