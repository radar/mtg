module Magic
  class Choice
    # The original choice holds the effect. Answering this question only
    # announces the target and puts the trigger on the stack.
    class TriggerTarget < Targeted
      attr_reader :ability

      def initialize(ability:, choice:)
        super(actor: choice.actor, event: ability.event)
        @ability = ability
        @choice = choice
      end

      def choices = @choice.choices
      def choice_amount = @choice.choice_amount
      def prompt = @choice.prompt
      def controller = @ability.controller
      def chooser = controller

      def resolve!(target:)
        raise ArgumentError, "Choose a legal target" unless choices.include?(target)

        @ability.choose_target!(@choice, target)
      end

      def decline!
        raise ArgumentError, "A target is required" if target_choices.min.positive?

        @ability.choose_target!(@choice, nil)
      end
    end
  end
end
