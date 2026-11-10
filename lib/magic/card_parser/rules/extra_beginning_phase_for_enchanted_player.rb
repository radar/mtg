# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "At the beginning of each of enchanted player's postcombat main phases, there is an additional beginning phase
      # after this phase." (Shadow of the Second Sun) -> a trigger on the second main phase that queues the extra phase.
      class ExtraBeginningPhaseForEnchantedPlayer < Data.define
        include Rule

        LINE = /\AAt the beginning of each of enchanted player's postcombat main phases, there is an additional beginning phase after this phase\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = %i[aura]
        def hook = :event_handlers
        def handled_event = "Events::SecondMainPhase"
        def class_base_name = "AdditionalBeginningPhaseTrigger"

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility
              def should_perform? = event.active_player == actor.attached_to

              def call
                game.current_turn.queue_additional_beginning_phase!
              end
            end
          RUBY
        end
      end
    end
  end
end
