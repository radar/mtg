# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Counter that spell unless its controller pays {1} for each {E} paid this way."
      class CounterUnlessPayPerEnergy < Data.define
        include Effect

        LINE = /\ACounter that spell unless its controller pays \{1\} for each \{E\} paid this way\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def earlier_target? = true
        def resolve_call = "counter_spell_unless_pay(target, generic: energy_paid) if energy_paid.positive?"
      end
    end
  end
end
