module Magic
  class Choice
    # The original choice holds the effect. Answering this question only
    # announces the target and puts the trigger on the stack.
    class TriggerTarget < Targeted
      def requires_original_player? = true

      attr_reader :ability

      def initialize(ability:, choice:)
        super(actor: choice.actor, event: ability.event)
        @ability = ability
        @choice = choice
      end

      def choices = @choice.choices
      def choices_for(index) = @choice.is_a?(TargetRoles) ? @choice.choices_for(index) : choices
      def choice_amount = @choice.choice_amount
      def prompt = @choice.prompt
      def controller = @ability.controller
      def chooser = controller

      def single_target? = target_choices.max == 1

      def resolve!(target: nil, targets: nil)
        raise ArgumentError, "Choose one target list" if targets && target
        selection = targets || [target].compact
        limits = target_choices
        unless selection.is_a?(Array) && (limits.min..limits.max).cover?(selection.size) &&
            (@choice.is_a?(TargetRoles) || selection.uniq.size == selection.size) && selection.all? { limits.include?(_1) }
          raise ArgumentError, "Choose legal, distinct targets"
        end

        if @choice.respond_to?(:targets_legal?) && !@choice.targets_legal?(selection)
          raise ArgumentError, "Illegal target combination"
        end

        @ability.choose_target!(@choice, selection)
      end

      def decline!
        raise ArgumentError, "A target is required" if target_choices.min.positive?

        @ability.choose_target!(@choice, nil)
      end
    end
  end
end
