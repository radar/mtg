# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Modular 3": enters with three +1/+1 counters; when it dies, you may put its +1/+1 counters on target
      # artifact creature.
      class Modular < Data.define(:amount)
        include Rule

        def self.parse(line)
          new(amount: Number.parse($~[:amount])) if (m = /\AModular (?<amount>\d+|\w+)\z/i.match(line))
        end

        def kinds = %i[creature]
        def hook = :death_triggers
        def class_base_name = "ModularTrigger"
        def body_source = "enters_with_counters \"+1/+1\", #{amount}\n"

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility::Death
              class MoveCounters < Magic::Choice::Targeted
                def initialize(actor:, amount:)
                  @amount = amount
                  super(actor: actor)
                end

                def choices = battlefield.creatures.select(&:artifact?)

                def choice_amount = 1

                def resolve!(target:)
                  target.add_counter("+1/+1", amount: @amount)
                end
              end

              def call
                amount = actor.counters.of_type(Counters::Plus1Plus1).count
                return if amount.zero?

                choice = MoveCounters.new(actor: actor, amount: amount)
                game.add_choice(choice) if choice.choices.any?
              end
            end
          RUBY
        end
      end
    end
  end
end
