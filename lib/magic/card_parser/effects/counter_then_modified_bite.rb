# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Put a +1/+1 counter on target creature you control, then each modified creature you control deals damage
      # equal to its power to target creature you don't control." (Signature Slam). Two targets chosen on casting
      # (`multi_target?`), like `Bite`; the counter goes on first, so it can make its target modified.
      class CounterThenModifiedBite < Data.define
        include Effect

        LINE = /\APut a \+1\/\+1 counter on target creature you control, then each modified creature you control deals damage equal to its power to target creature you don't control\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def multi_target? = true
        def distinct_targets? = false
        def target_choices = "[battlefield.controlled_by(controller).creatures, battlefield.not_controlled_by(controller).creatures]"

        def resolve_call
          "mine, victim = targets\nadd_counter \"+1/+1\", to: mine if mine\ncontroller.creatures.select(&:modified?).each { _1.bite!(victim) }"
        end
      end
    end
  end
end
