# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Mentor": whenever this creature attacks, put a +1/+1 counter on target attacking creature with lesser power.
      class Mentor < Data.define
        include Rule

        def self.parse(line)
          new if line.match?(/\AMentor\z/i)
        end

        def kinds = %i[creature]
        def hook = :event_handlers
        def handled_event = "Events::CreatureAttacked"
        def class_base_name = "MentorTrigger"

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility
              class CounterChoice < Magic::Choice::Targeted
                def choices = battlefield.creatures.attacking.select { _1.power < actor.power }

                def choice_amount = 1

                def resolve!(target:)
                  target.add_counter("+1/+1")
                end
              end

              def should_perform? = event.attacker == actor

              def call
                choice = CounterChoice.new(actor: actor)
                game.add_choice(choice) if choice.choices.any?
              end
            end
          RUBY
        end
      end
    end
  end
end
