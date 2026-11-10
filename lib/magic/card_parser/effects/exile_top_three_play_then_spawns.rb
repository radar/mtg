# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Exile the top three cards of your library. You may play those cards this turn. At the beginning of the next end
      # step, if any of those cards remain exiled, put them into your graveyard, then create a 0/1 colorless Eldrazi
      # Spawn creature token for each card put into your graveyard this way. Those tokens have "Sacrifice this token:
      # Add {C}."" (Glimpse the Impossible). The exiled cards get this-turn play permission. A one-shot game listener
      # waits for the next end step and queues a delayed trigger whose "if" is checked on trigger and on resolution
      # (CR 603.4). `create_eldrazi_spawn` supplies the Spawn tokens with their mana ability.
      class ExileTopThreePlayThenSpawns < Data.define
        include Effect

        LINE = /\AExile the top three cards of your library\. You may play those cards this turn\. At the beginning of the next end step, if any of those cards remain exiled, put them into your graveyard, then create a 0\/1 colorless Eldrazi Spawn creature token for each card put into your graveyard this way\. Those tokens have "Sacrifice this token: Add \{C\}\."\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def definitions
          <<~RUBY
            class EndStepSpawnTrigger < TriggeredAbility
              attr_accessor :cards

              def remaining = cards.select { _1.zone&.exile? }

              def should_perform? = remaining.any?

              def call
                moved = remaining
                moved.each { _1.move_to_graveyard! }
                actor.create_eldrazi_spawn(moved.size) if moved.any?
              end
            end

            class EndStepSpawnListener
              def initialize(game:, source:, cards:)
                @game = game
                @source = source
                @cards = cards
              end

              def receive_event(event)
                return unless event.is_a?(Events::BeginningOfEndStep)

                @game.unsubscribe(self)
                ability = EndStepSpawnTrigger.new(actor: @source, event: event)
                ability.cards = @cards
                return unless ability.trigger!

                @game.queue_triggers? ? @game.queue_trigger!(ability) : ability.call
              end
            end
          RUBY
        end

        def resolve_call
          <<~RUBY.chomp
            (cards = controller.library.cards.first(3)
             cards.each do |card|
               card.exile!
               game.play_permissions.grant_until_end_of_turn(card:, player: controller)
             end
             game.subscribe(EndStepSpawnListener.new(game:, source: #{THIS}, cards:)))
          RUBY
        end
      end
    end
  end
end
