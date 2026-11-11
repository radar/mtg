# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "[Up to one] target creature [you control] can't be blocked this turn." (Kaito, Cunning Infiltrator's +1)
      # -> target.cant_be_blocked_this_turn!
      class TargetCantBeBlockedThisTurn < Data.define(:reference)
        include Effect

        LINE = /\A(?<target>#{PermanentTarget::PATTERN}) can't be blocked this turn\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text)) && PermanentTarget.creature?(m)

          new(reference: m)
        end

        def target_choices = PermanentTarget.choices(reference)
        def optional_target? = PermanentTarget.optional?(reference)

        def resolve_call = "target.cant_be_blocked_this_turn!"
      end
    end
  end
end
