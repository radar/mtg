# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "When you next cast an instant or sorcery spell this turn, copy it. You may choose new targets for the copy."
      # (Rimefire Torque.) A one-shot delayed trigger registered on the source for the rest of the turn
      # (`register_turn_trigger`); it marks itself used as it triggers so only the next spell is copied.
      class NextSpellThisTurnCopy < Data.define
        include Effect

        LINE = /\AWhen you next cast an instant or sorcery spell this turn, copy it\. You may choose new targets for the copy\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def definitions
          <<~RUBY
            class NextSpellCopyTrigger < TriggeredAbility::SpellCast
              KEY = :next_spell_copy

              def should_perform?
                return false unless you? && (spell.instant? || spell.sorcery?) && !actor.triggered_once_this_turn?(KEY)

                actor.trigger_once_this_turn!(KEY)
                true
              end

              def call
                Magic::CopyEffect.resolve_with_choice!(actor: spell, receiver: spell, targets: event.targets, copies: 1)
              end
            end
          RUBY
        end

        def resolve_call = "#{Effect::THIS}.register_turn_trigger(Events::SpellCast, NextSpellCopyTrigger)"
      end
    end
  end
end
