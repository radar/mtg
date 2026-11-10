# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # Nadu, Winged Wisdom: "Creatures you control have "Whenever ~ becomes the target of a spell or ability, reveal
      # the top card of your library. If it's a land card, put it onto the battlefield. Otherwise, put it into your
      # hand. This ability triggers only twice each turn."" An `Events::BecameTarget` handler; each targeted creature
      # tracks its own two triggers per turn (`trigger_once_this_turn!` with a slot number).
      class CreaturesRevealWhenTargeted < Data.define
        include Rule

        REVEAL = "reveal the top card of your library\\. If it's a land card, put it onto the battlefield\\. Otherwise, put it into your hand\\. This ability triggers only twice each turn\\."
        # Nadu's granted form, and the Alchemy rebalanced form (A-Nadu) which triggers directly on any creature you control.
        LINE = /\A(?:Creatures you control have "Whenever (?:~|this creature) becomes|Whenever a creature you control becomes) the target of a spell or ability, #{REVEAL}"?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :event_handlers
        def class_base_name = "TargetedRevealTrigger"
        def handled_event = "Events::BecameTarget"

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility
              LIMIT = 2

              def should_perform?
                creature = event.permanent
                creature.creature? && creature.controller == controller && !limit_reached?(creature)
              end

              def trigger!
                return false unless should_perform?

                event.permanent.trigger_once_this_turn!([self.class, next_slot(event.permanent)])
                true
              end

              def call
                top = controller.library.first
                return unless top

                reveal_cards [top]
                if top.land?
                  Permanent.put_onto_battlefield(card: top, game: game, from_zone: top.zone, controller: controller)
                else
                  move_card top, to: controller.hand
                end
              end

              private

              def limit_reached?(creature) = next_slot(creature).nil?

              def next_slot(creature)
                LIMIT.times.find { |slot| !creature.triggered_once_this_turn?([self.class, slot]) }
              end
            end
          RUBY
        end
      end
    end
  end
end
