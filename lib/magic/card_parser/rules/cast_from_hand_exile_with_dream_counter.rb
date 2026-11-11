# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Whenever you cast an instant or sorcery spell from your hand, exile that card with a dream counter on it instead
      # of putting it into your graveyard as it resolves." (Goliath Daydreamer.) The trigger marks the spell
      # (`exile_with_dream_counter`); `Actions::Cast#resolve!` then exiles the card with the counter rather than moving
      # it to the graveyard.
      class CastFromHandExileWithDreamCounter < Data.define
        include Rule

        LINE = /\AWhenever you cast an instant or sorcery spell from your hand, exile that card with a dream counter on it instead of putting it into your graveyard as it resolves\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :event_handlers
        def handled_event = "Events::SpellCast"
        def class_base_name = "DreamCounterSpellCastTrigger"

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility::SpellCast
              def should_perform?
                event.player == controller && (spell.instant? || spell.sorcery?) && spell.origin_zone&.hand?
              end

              def call
                spell.exile_with_dream_counter = true
              end
            end
          RUBY
        end
      end
    end
  end
end
