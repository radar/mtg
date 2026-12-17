module Magic
  class Choice
    # 800.4g. Only the decision changes hands. The original player, target
    # and controller on the underlying choice retain their meanings.
    class ReplacementChooser < Targeted
      attr_reader :original, :chooser

      def initialize(original:, chooser:)
        super(actor: original.actor)
        @original = original
        @chooser = chooser
      end

      def requires_original_player? = true
      def targets? = false
      def choice_amount = 1
      def prompt = "Choose a player to make the pending decision"
      def choices = game.opponents(chooser)

      def resolve!(target:)
        raise ArgumentError, "Choose a remaining opponent" unless choices.include?(target)

        game.choices.add(original.assign_decision_to(target))
      end
    end
  end
end
