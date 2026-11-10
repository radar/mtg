module Magic
  module Tokens
    # A {2}{R} 2/2 red Weird creature token: "Whenever you cast a noncreature spell, put a +1/+1 counter on
    # Spellgorger Weird." (Ral and the Implicit Maze.)
    SpellgorgerWeird = Token.create("Spellgorger Weird") do
      creature_type "Weird"
      power 2
      toughness 2
      colors :red

      def mana_value = 3

      def event_handlers
        { Events::SpellCast => SpellgorgerWeird::SpellCastTrigger }
      end
    end

    class SpellgorgerWeird
      class SpellCastTrigger < TriggeredAbility::SpellCast
        def should_perform? = you? && !spell.creature?

        def call
          add_counter("+1/+1", to: actor)
        end
      end
    end
  end
end
