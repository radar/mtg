# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "~ can't be blocked this turn." (after "If you do, ...": Gravelgill Scoundrel)
      class CantBeBlockedThisTurn < Data.define
        include Effect

        LINE = /\A(?:~|it) can't be blocked this turn\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call = "#{THIS}.cant_be_blocked_this_turn!"
      end
    end
  end
end
