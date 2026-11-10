# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "You become the monarch." -> controller.become_monarch!
      class BecomeMonarch < Data.define
        include Effect

        LINE = /\AYou become the monarch\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call = "controller.become_monarch!"
      end
    end
  end
end
