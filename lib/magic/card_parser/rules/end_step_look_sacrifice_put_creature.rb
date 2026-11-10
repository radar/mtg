# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "At the beginning of your end step, if you control a creature, look at the top seven cards of your library. Then
      # you may sacrifice a creature. If you do, you may put a creature card with mana value X or less from among those
      # cards onto the battlefield, where X is 1 plus the sacrificed creature's mana value. Put the rest on the bottom
      # of your library in a random order." (Birthing Ritual). A `BeginningOfEndStep` trigger queueing a may-sacrifice
      # `Choice`; the sacrifice then queues a `Choice` over the creature cards that fit. Declining either puts every
      # looked-at card on the bottom in random order.
      class EndStepLookSacrificePutCreature < Data.define(:count)
        include Rule

        NUMBERS = { "three" => 3, "four" => 4, "five" => 5, "six" => 6, "seven" => 7 }.freeze
        LINE = /\AAt the beginning of your end step, if you control a creature, look at the top (?<count>#{NUMBERS.keys.join('|')}) cards of your library\. Then you may sacrifice a creature\. If you do, you may put a creature card with mana value X or less from among those cards onto the battlefield, where X is 1 plus the sacrificed creature's mana value\. Put the rest on the bottom of your library in a random order\.?\z/i

        def self.parse(line)
          new(count: NUMBERS.fetch($~[:count].downcase)) if LINE.match(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :event_handlers
        def class_base_name = "LookSacrificePutTrigger"
        def handled_event = "Events::BeginningOfEndStep"

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility::BeginningOfEndStep
              module BottomsTheRest
                private

                def bottom(cards)
                  cards.shuffle.each do |card|
                    chooser.library.remove(card)
                    chooser.library.push(card)
                  end
                end
              end

              class PutChoice < Magic::Choice
                include BottomsTheRest

                attr_reader :looked_at, :choices

                def initialize(actor:, looked_at:, max_mana_value:)
                  super(actor: actor)
                  @looked_at = looked_at
                  @choices = looked_at.select { _1.creature? && _1.mana_value <= max_mana_value }
                end

                def resolve!(target: nil)
                  raise ArgumentError, "\#{target.name} is not a valid choice" if target && !choices.include?(target)

                  if target
                    Permanent.put_onto_battlefield(card: target, game: game, from_zone: target.zone, controller: chooser)
                  end
                  bottom(looked_at - [target])
                end

                def decline!
                  resolve!
                end
              end

              class SacrificeChoice < Magic::Choice::May
                include BottomsTheRest

                attr_reader :looked_at

                def initialize(actor:, looked_at:)
                  super(actor: actor)
                  @looked_at = looked_at
                end

                def choices = battlefield.controlled_by(chooser).creatures

                def resolve!(target:)
                  raise ArgumentError, "\#{target.name} is not a valid choice" unless choices.include?(target)

                  max_mana_value = target.mana_value + 1
                  sacrifice target
                  choice = PutChoice.new(actor: actor, looked_at: looked_at, max_mana_value: max_mana_value)
                  choice.choices.empty? ? choice.resolve! : game.choices.add(choice)
                end

                def decline!
                  bottom(looked_at)
                end
              end

              def should_perform? = controllers_end_step? && controls_creature?

              def controls_creature? = battlefield.controlled_by(controller).creatures.any?

              def call
                return unless controls_creature?

                game.choices.add(SacrificeChoice.new(actor: actor, looked_at: controller.library.first(#{count})))
              end
            end
          RUBY
        end
      end
    end
  end
end
