# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Vanishing 2": enters with two time counters; at the beginning of your upkeep remove one, and when the last
      # is removed, sacrifice it.
      class Vanishing < Data.define(:amount)
        include Rule

        def self.parse(line)
          new(amount: Number.parse($~[:amount])) if (m = /\AVanishing (?<amount>\d+|\w+)\z/i.match(line))
        end

        def kinds = %i[creature enchantment artifact]
        def hook = :event_handlers
        def handled_event = "Events::BeginningOfUpkeep"
        def class_base_name = "VanishingTrigger"
        def body_source = "enters_with_counters \"time\", #{amount}\n"

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility::BeginningOfYourUpkeep
              def should_perform? = super && actor.counters.of_type(Counters::Time).any?

              def call
                actor.remove_counter(counter_type: Counters::Time)
                actor.sacrifice! if actor.counters.of_type(Counters::Time).none?
              end
            end
          RUBY
        end
      end
    end
  end
end
