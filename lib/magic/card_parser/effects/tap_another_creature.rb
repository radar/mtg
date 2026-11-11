# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "you may tap another untapped creature you control. If you do, ...": like SacrificePermanent, the
      # "may" is the choice itself (`Choice::TapUntappedCreature`, `game.resolve_choice!(tap: creature)`) and
      # the "If you do" effects run after it is accepted. Only added to the game when there is a creature to tap.
      class TapAnotherCreature < Data.define
        include Effect

        LINE = /\ATap another untapped creature you control\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def may_choice? = true
        def choice_base = "Magic::Choice::TapUntappedCreature"
        def choice_class_name = "TapCreatureChoice"
        def choice_args = ""
        def choice_guard = "#{choice_base}.new(actor: #{Effect::THIS}).candidates.any?"
      end
    end
  end
end
