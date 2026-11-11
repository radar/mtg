# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Until end of turn, another target Goblin you control gains flying and "When ~ deals combat damage, sacrifice it.""
      # (Dropkick Bomber): keywords until end of turn plus a trigger registered on the creature for the rest of the turn
      # (`register_turn_trigger`). In the granted trigger, "~" and "it" are that creature (the trigger's actor), and it
      # fires on combat damage to anything.
      class GrantKeywordsAndCombatDamageTrigger < Data.define(:reference, :keywords, :effect_list)
        include Effect

        LINE = /\AUntil end of turn, #{PermanentTarget::REFERENCE} gains (?:(?<keywords>[\w ,]+?) and )?"(?:When|Whenever) ~ deals combat damage, (?<effects>[^"]+?)\.?"\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          keywords = m[:keywords] ? Rules::Keywords.phrase(m[:keywords]) : []
          return unless keywords

          effect_list = EffectList.parse(m[:effects]) or return
          new(reference: PermanentTarget.reference(m), keywords:, effect_list:)
        end

        def target_choices = reference.choices
        def optional_target? = reference.optional
        def earlier_target? = !!reference.earlier_target?

        def definitions
          body = "def should_perform?\n  event.source == actor\nend\n\n#{effect_list.trigger_source}"
          "class GrantedCombatDamageTrigger < TriggeredAbility\n#{body.gsub(/^(?=.)/, '  ')}end\n"
        end

        def resolve_call
          lines = keywords.map { "give_keyword #{reference.object}, #{_1.inspect}" }
          lines << "#{reference.object}.register_turn_trigger(Events::CombatDamageDealt, GrantedCombatDamageTrigger)"
          lines.join("\n")
        end
      end
    end
  end
end
