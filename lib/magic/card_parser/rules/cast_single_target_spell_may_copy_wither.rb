# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Whenever you cast an instant or sorcery spell with a single target, you may copy it. If you do, those spells
      # gain wither. You may choose new targets for the copy." (Spinerock Tyrant.) A may-choice holds the spell and its
      # targets; accepting gives the spell wither and copies it through `CopyEffect.resolve_with_choice!`, which offers
      # the new-targets choice.
      class CastSingleTargetSpellMayCopyWither < Data.define
        include Rule

        LINE = /\AWhenever you cast an instant or sorcery spell with a single target, you may copy it\. If you do, those spells gain wither\. You may choose new targets for the copy\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :event_handlers
        def handled_event = "Events::SpellCast"
        def class_base_name = "SpellCastTrigger"

        def class_source(name)
          <<~RUBY
            class MayCopyWitherChoice < Magic::Choice::May
              def initialize(actor:, spell:, targets:)
                super(actor:)
                @spell = spell
                @targets = targets
              end

              def resolve!
                @spell.gain_keyword_as_spell!(Keywords::WITHER)
                Magic::CopyEffect.resolve_with_choice!(actor:, receiver: @spell, targets: @targets, copies: 1)
              end
            end

            class #{name} < TriggeredAbility::SpellCast
              def should_perform?
                you? && (spell.instant? || spell.sorcery?) && event.targets.size == 1
              end

              def call
                game.choices.add(MayCopyWitherChoice.new(actor:, spell:, targets: event.targets))
              end
            end
          RUBY
        end
      end
    end
  end
end
