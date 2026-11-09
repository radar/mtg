# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Adapt 2." -> put two +1/+1 counters on ~ if it has none.
      class Adapt < Data.define(:amount)
        include Effect

        LINE = /\AAdapt (?<amount>\d+)\.?\z/i

        def self.parse(text)
          new(amount: $~[:amount].to_i) if LINE.match(text)
        end

        def resolve_call
          %(add_counter "+1/+1", to: #{THIS}, amount: #{amount} if #{THIS}.counters.of_type(Counters::Plus1Plus1).none?)
        end
      end
    end
  end
end
