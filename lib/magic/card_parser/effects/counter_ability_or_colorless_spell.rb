# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Counter target triggered ability or colorless spell." The target is a triggered ability or a colorless spell
      # (other than this one) on the stack.
      class CounterAbilityOrColorlessSpell < Data.define
        include Effect

        LINE = /\ACounter target triggered ability or colorless spell\.?\z/i

        def self.parse(text)
          new if LINE.match(text)
        end

        def target_choices
          "game.stack.abilities.grep(Magic::TriggeredAbility) + " \
            "game.stack.spells.select { _1.card != #{Effect::THIS} && _1.card.colorless? }"
        end

        def resolve_call = "target.is_a?(Magic::Actions::Cast) ? counter_spell(target) : counter_ability(target)"
      end
    end
  end
end
