# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "When ~ enters and at the beginning of your upkeep, look at the top card of your library. If it's a card of the
      # chosen type, you may reveal it and put it into your hand. If you don't put the card into your hand, you may put
      # it into your graveyard." (Gathering Stone.) Hooks both `etb_triggers` (via the hook) and the upkeep
      # `event_handlers` (via `body_source`). A `TopCardChoice` offers hand / graveyard / nothing; the hand option
      # checks the chosen creature type when it resolves, so the ETB look can queue behind the type choice.
      class EtbAndUpkeepLookTopChosenTypeToHand < Data.define
        include Rule

        LINE = /\AWhen ~ enters and at the beginning of your upkeep, look at the top card of your library\. If it'?s a card of the chosen type, you may reveal it and put it into your hand\. If you don'?t put the card into your hand, you may put it into your graveyard\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :etb_triggers
        def class_base_name = "LookTopCardTrigger"

        def body_source
          <<~RUBY
            class LookTopCardChoice < Magic::Choice
              attr_reader :card

              def initialize(actor:, card:)
                super(actor: actor)
                @card = card
              end

              def choices = [:hand, :graveyard, :nothing]

              def resolve!(destination:)
                raise ArgumentError, "\#{destination} is not one of \#{choices.join(', ')}" unless choices.include?(destination)
                return unless controller.library.first.equal?(card)

                case destination
                when :hand
                  raise ArgumentError, "\#{card.name} is not of the chosen type" unless card.type?(actor.chosen_creature_type)

                  reveal_cards([card])
                  card.move_to_hand!
                when :graveyard
                  card.discard!
                end
              end
            end

            module LookTopCard
              # `after_pending: true` queues the look behind choices already waiting (the creature type), since the
              # newest choice is answered first.
              def self.call(actor:, game:, after_pending: false)
                card = actor.controller.library.first
                return unless card

                game.choices.add(LookTopCardChoice.new(actor: actor, card: card))
                game.choices.push(game.choices.shift) if after_pending
              end
            end

            class LookTopCardUpkeepTrigger < TriggeredAbility::BeginningOfYourUpkeep
              def call
                LookTopCard.call(actor: actor, game: game)
              end
            end

            def event_handlers = { Events::BeginningOfUpkeep => LookTopCardUpkeepTrigger }
          RUBY
        end

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility::EnterTheBattlefield
              def call
                # The "As ~ enters, choose a creature type" trigger may still be waiting beneath this one; let it ask
                # first so the look is offered once the type is known.
                game.stack.resolve_stack! if actor.chosen_creature_type.nil?
                LookTopCard.call(actor: actor, game: game, after_pending: true)
              end
            end
          RUBY
        end
      end
    end
  end
end
