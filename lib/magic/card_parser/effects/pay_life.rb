# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "you may pay 1 life. If you do, ...": the "may" is the choice itself (Choice::PayLife), and
      # the "If you do" effects run after it is accepted and paid (see EffectList). Only added to the
      # game when the controller has enough life. Like PayEnergy.
      class PayLife < Data.define(:amount)
        include Effect

        LINE = /\APay (?<amount>\d+|\w+) life\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(amount: Number.parse(m[:amount]))
        end

        def may_choice? = true
        def choice_base = "Magic::Choice::PayLife"
        def choice_class_name = "PayLifeChoice"
        def choice_args = "amount: #{amount}"
        def choice_guard = "#{choice_base}.new(actor: #{Effect::THIS}, #{choice_args}).can_pay?"
      end
    end
  end
end
