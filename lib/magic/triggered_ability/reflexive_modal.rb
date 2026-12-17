# frozen_string_literal: true

module Magic
  class TriggeredAbility
    # "When you do, choose one -- ...": a reflexive trigger (603.12) whose mode, and that mode's target, are chosen as
    # it goes on the stack (700.2b). `choice` is the card's mode choice (see `TriggeredAbility::Modal`).
    class ReflexiveModal < Reflexive
      include Modal

      def mode_choice = @choice
    end
  end
end
