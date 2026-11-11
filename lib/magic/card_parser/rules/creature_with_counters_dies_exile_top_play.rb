# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Whenever a creature you control with one or more counters on it dies, exile that many cards from the top of
      # your library. Until your next end step, you may play those cards." (Shadow Urchin.) The dead permanent keeps
      # its counters, so the count is read from `event.permanent`; the cards are playable through
      # `game.play_permissions.grant_until_next_end_step`.
      class CreatureWithCountersDiesExileTopPlay < Data.define
        include Rule

        LINE = /\AWhenever a creature you control with one or more counters on it dies, exile that many cards from the top of your library\. Until your next end step, you may play those cards\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = %i[creature]
        def hook = :event_handlers
        def handled_event = "Events::CreatureDied"
        def class_base_name = "CreatureDiesTrigger"

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility
              def should_perform?
                event.permanent.controller == controller && event.permanent.counters.any?
              end

              def call
                controller.library.first(event.permanent.counters.count).each do |card|
                  exile_target(card)
                  game.play_permissions.grant_until_next_end_step(card:, player: controller)
                end
              end
            end
          RUBY
        end
      end
    end
  end
end
