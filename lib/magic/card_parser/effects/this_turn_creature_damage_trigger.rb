# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Whenever a creature you control deals combat damage to a player or planeswalker this turn, draw a card."
      # (Flitterwing Nuisance) -- a delayed trigger registered on the source permanent for the rest of the turn
      # (`register_turn_trigger`), like GrantDamageTrigger but for any creature the controller has.
      class ThisTurnCreatureDamageTrigger < Data.define(:effect_list)
        include Effect

        LINE = /\AWhenever a creature you control deals combat damage to a player or planeswalker this turn, (?<effects>.+?)\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          effect_list = EffectList.parse(m[:effects]) or return
          new(effect_list:)
        end

        def definitions
          body = "def should_perform?\n  event.source.creature? && event.source.controller == controller && " \
                 "(event.target.is_a?(Magic::Player) || event.target.planeswalker?)\nend\n\n#{effect_list.trigger_source}"
          "class ThisTurnDamageTrigger < TriggeredAbility\n#{body.gsub(/^(?=.)/, '  ')}end\n"
        end

        def resolve_call = "#{Effect::THIS}.register_turn_trigger(Events::CombatDamageDealt, ThisTurnDamageTrigger)"
      end
    end
  end
end
