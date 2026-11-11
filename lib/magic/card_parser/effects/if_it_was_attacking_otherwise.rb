# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "draw a card if it was attacking. Otherwise, ~ deals 1 damage to each opponent." (Garna, Bloodfist of Keld,
      # after "Whenever another creature you control dies"): "it" is the creature that died (`event.permanent`), and
      # "attacking" asks the turn's combat. Both halves must be plain effects; this parses into a `ConditionalEffect`
      # with the second half as its `otherwise`.
      module IfItWasAttackingOtherwise
        LINE = /\A(?<then>[^.]+?) if it was attacking\. Otherwise, (?<else>[^.]+)\.?\z/i
        CONDITION = "game.current_turn.combat&.attacking?(event.permanent)"

        def self.parse(text)
          return unless (m = LINE.match(text))

          effects = EffectList.parse_sentence(m[:then]) or return
          otherwise = EffectList.parse_sentence(m[:else]) or return
          return unless ConditionalEffect.plain?(effects) && ConditionalEffect.plain?(otherwise)

          ConditionalEffect.new(condition: CONDITION, effects: [effects], otherwise: [otherwise])
        end
      end
    end
  end
end
