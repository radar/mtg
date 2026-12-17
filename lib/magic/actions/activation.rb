module Magic
  module Actions
    # 702.61. Check both when proposing costs and when submitting the action.
    module Activation
      def split_second_reason
        return if is_a?(ActivateManaAbility)
        return unless game.stack.split_second?

        "Nonmana abilities can't be activated while a spell with split second is on the stack"
      end

      def illegal_reason
        split_second_reason || super
      end
    end
  end
end
