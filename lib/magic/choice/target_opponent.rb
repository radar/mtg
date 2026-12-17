module Magic
  class Choice
    # "... target opponent ..." in a triggered ability. Return a subclass from the trigger's `target_choice`, so the
    # opponent is chosen as the trigger is put on the stack (603.3d) and hexproof applies. The subclass implements
    # `resolve!(target:)` with the effect. In a multiplayer game only the chosen opponent is affected.
    class TargetOpponent < Targeted
      def choices = game.opponents(controller)
      def choice_amount = 1
      def prompt = "Choose target opponent."
    end
  end
end
