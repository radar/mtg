# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "When you next cast an instant or sorcery spell this turn, copy it. You may choose new targets for the copy."
      # (Rimefire Torque), also "... copy that spell." (Teach by Example). A one-shot delayed trigger
      # (`Game#add_delayed_trigger`, gone at the end of the turn): it works from a spell that has already resolved
      # and outlives the permanent that made it (rule 603.7). Each registration gets its own subclass whose closure
      # remembers the controller and whether it has fired, so only the next spell is copied.
      class NextSpellThisTurnCopy < Data.define
        include Effect

        LINE = /\AWhen you next cast an instant or sorcery spell this turn, copy (?:it|that spell)\. You may choose new targets for the copy\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def definitions
          <<~RUBY
            class NextSpellCopyTrigger < TriggeredAbility::SpellCast
              def should_perform?
                return false unless you? && (spell.instant? || spell.sorcery?) && !used?

                use!
                true
              end

              def call
                Magic::CopyEffect.resolve_with_choice!(actor: spell, receiver: spell, targets: event.targets, copies: 1)
              end
            end
          RUBY
        end

        def resolve_call
          <<~RUBY.chomp
            caster = controller
            used = false
            trigger_class = Class.new(NextSpellCopyTrigger) do
              define_method(:controller) { caster }
              define_method(:used?) { used }
              define_method(:use!) { used = true }
            end
            game.add_delayed_trigger(source: #{THIS}, event_class: Events::SpellCast, trigger_class:)
          RUBY
        end
      end
    end
  end
end
