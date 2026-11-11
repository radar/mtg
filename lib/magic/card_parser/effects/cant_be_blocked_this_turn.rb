# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "~ can't be blocked this turn." (after "If you do, ...": Gravelgill Scoundrel)
      # "Another target creature with power 2 or less can't be blocked this turn." (Goblin Smuggler): a target.
      class CantBeBlockedThisTurn < Data.define(:targets, :optional)
        include Effect

        LINE = /\A(?:~|it) can't be blocked this turn\.?\z/i
        TARGETED = /\A#{PermanentTarget::PATTERN} can't be blocked this turn\.?\z/i

        def self.parse(text)
          return new(targets: nil, optional: false) if LINE.match?(text)
          return unless (m = TARGETED.match(text)) && PermanentTarget.creature?(m)

          new(targets: PermanentTarget.choices(m), optional: PermanentTarget.optional?(m))
        end

        def target_choices = targets
        def optional_target? = optional
        def resolve_call = "#{targets ? 'target' : THIS}.cant_be_blocked_this_turn!"
      end
    end
  end
end
