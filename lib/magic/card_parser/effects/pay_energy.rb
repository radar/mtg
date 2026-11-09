# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "you may pay {E}{E}. If you do, ...": the "may" is the choice itself (Choice::PayEnergy), and
      # the "If you do" / "When you do" effects run after it is accepted and paid (see EffectList).
      # Only added to the game when the controller has enough energy.
      class PayEnergy < Data.define(:amount)
        include Effect

        LINE = /\APay (?<energy>(?:\{E\})+)\.?\z/i

        def self.parse(text)
          new(amount: $~[:energy].scan("{E}").size) if LINE.match(text)
        end

        def may_choice? = true
        def choice_base = "Magic::Choice::PayEnergy"
        def choice_class_name = "PayEnergyChoice"
        def choice_args = "amount: #{amount}"
        def choice_guard = "#{choice_base}.new(actor: #{Effect::THIS}, #{choice_args}).can_pay?"
      end
    end
  end
end
