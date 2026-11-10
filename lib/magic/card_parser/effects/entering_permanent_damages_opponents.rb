# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "It deals damage equal to its power to each opponent." in a "Whenever another <Type> you control enters"
      # trigger: "it" is the permanent that entered (`event.permanent`), Champion of the Path.
      class EnteringPermanentDamagesOpponents < Data.define
        include Effect

        LINE = /\AIt deals damage equal to its power to each opponent\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call
          "game.opponents(controller).each { |opponent| event.permanent.deal_damage event.permanent.power, to: opponent }"
        end
      end
    end
  end
end
