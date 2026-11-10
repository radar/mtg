# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Whenever one or more +1/+1 counters are put on ~, put a creature card exiled with ~ onto the battlefield under
      # your control with a finality counter on it. It gains haste. Sacrifice it at the beginning of the next end step."
      # (Emperor of Bones). A trigger on `CounterAddedToPermanent` that asks which creature card exiled with the
      # permanent to return, then puts it onto the battlefield with a finality counter, haste and an end-step sacrifice.
      class CountersPutReturnExiledWithCreature < Data.define(:counter)
        include Rule

        LINE = /\AWhenever one or more (?<counter>\+1\/\+1) counters are put on ~, put a creature card exiled with ~ onto the battlefield under your control with a finality counter on it\. It gains haste\. Sacrifice it at the beginning of the next end step\.?\z/i

        def self.parse(line)
          new(counter: $~[:counter]) if LINE.match(line)
        end

        def kinds = %i[creature]
        def hook = :event_handlers
        def class_base_name = "CountersReturnTrigger"
        def handled_event = "Events::CounterAddedToPermanent"

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility
              class ReturnChoice < Magic::Choice::Targeted
                def choices = actor.exiled_cards.select { _1.zone&.exile? && _1.creature? }

                def choice_amount = 1

                def resolve!(target:)
                  raise ArgumentError, "\#{target.name} is not a valid choice" unless choices.include?(target)

                  creature = Permanent.put_onto_battlefield(game: game, card: target, from_zone: target.zone, controller: controller, counters: { "finality" => 1 })
                  # It is a new object now (CR 400.7), so it is no longer "exiled with" this creature.
                  actor.remove_from_exile(target)
                  creature.grant_haste!(until_eot: false)
                  creature.register_turn_trigger(Events::BeginningOfEndStep, Blitz::EndStepSacrificeTrigger)
                end
              end

              def should_perform?
                event.permanent == actor && Counters[event.counter_type] == Counters::Plus1Plus1
              end

              def call
                choice = ReturnChoice.new(actor:)
                game.add_choice(choice) if choice.choices.any?
              end
            end
          RUBY
        end
      end
    end
  end
end
