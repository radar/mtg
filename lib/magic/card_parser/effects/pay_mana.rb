# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "you may pay {1}{W}. If you do, ...": the "may" is the choice itself (Choice::PayMana), and
      # the "If you do" effects run after it is accepted and paid (see EffectList). Only added to the
      # game when the controller can afford it. A bare "Pay {1}" reads the same way (optional).
      #
      # "you may pay {2}. If you don't, blight 2." (Chaos Spewer): `otherwise` holds the "If you don't"
      # effects. They run when the choice is declined, and straight away when the cost can't be paid.
      class PayMana < Data.define(:mana, :otherwise)
        include Effect

        def initialize(mana:, otherwise: []) = super

        LINE = /\APay (?<mana>(?:\{[^}]+\})+)\.?\z/i

        def self.parse(text)
          return if text.include?("{X}") # PayX's

          new(mana: ManaCost.parse(LINE.match(text)[:mana]).to_h) if LINE.match?(text)
        end

        def may_choice? = true
        def choice_base = "Magic::Choice::PayMana"
        def choice_class_name = "PayManaChoice"
        def choice_args = "mana: #{mana.inspect}"
        def choice_guard = "#{choice_base}.new(actor: #{Effect::THIS}, #{choice_args}).can_pay?"
      end
    end
  end
end
