# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "you may tap another untapped creature you control. If you do, ...": like SacrificePermanent, the
      # "may" is the choice itself (`Choice::TapUntappedCreature`, `game.resolve_choice!(tap: creature)`) and
      # the "If you do" effects run after it is accepted. Only added to the game when there is a creature to tap.
      # "another untapped Merfolk you control" (Meanders Guide) narrows the candidates to that creature type.
      class TapAnotherCreature < Data.define(:type)
        include Effect

        LINE = /\ATap another untapped (?:creature|(?<type>#{PermanentTarget::CREATURE_TYPES})) you control\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(type: m[:type]&.capitalize)
        end

        def may_choice? = true
        def choice_base = "Magic::Choice::TapUntappedCreature"
        def choice_class_name = "TapCreatureChoice"
        def choice_args = type ? "type: #{type.inspect}" : ""
        def choice_guard = "#{choice_base}.new(actor: #{Effect::THIS}#{type ? ", type: #{type.inspect}" : ''}).candidates.any?"
      end
    end
  end
end
