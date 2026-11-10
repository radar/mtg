# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "You may pay any amount of life." The effects after it ("If you do, draw that many cards.") run once the
      # amount is chosen, reading `life_paid` (see Choice::PayAnyLifeThen).
      class PayAnyLife < Data.define
        include Effect

        # EffectList strips a leading "you may" and retries with an implied "You".
        LINE = /\A(?:You )?(?:may )?pay any amount of life\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def may_choice? = true

        def choice_base = "Magic::Choice::PayAnyLifeThen"
        def choice_class_name = "PayAnyLifeChoice"
      end
    end
  end
end
