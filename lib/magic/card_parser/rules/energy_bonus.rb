# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "If you would get one or more {E}, you get that many plus one {E} instead." (Izzet Generatorium): a
      # `CounterAmountChange` replacement on energy counters the controller would get.
      class EnergyBonus < Data.define
        include Rule

        LINE = /\AIf you would get one or more \{E\}, you get that many plus one \{E\} instead\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS

        def body_source
          <<~RUBY
            class EnergyBonus < ReplacementEffect::CounterAmountChange
              def self.matchers = [Effects::AddCounterToPlayer]

              def applies?(effect)
                Counters[effect.counter_type] == Counters::Energy && effect.amount.positive? && effect.target == receiver.controller
              end

              private

              def new_amount(amount) = amount + 1
            end

            def replacement_effects = EnergyBonus.registrations
          RUBY
        end
      end
    end
  end
end
