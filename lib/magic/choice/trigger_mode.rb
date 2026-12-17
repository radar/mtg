module Magic
  class Choice
    # 700.2b: the mode of a modal triggered ability (`TriggeredAbility::Modal`) is chosen as it is put on the stack.
    # Answering this only records the mode. The trigger then gets its target, if the mode has one, and goes on the stack.
    class TriggerMode < Choice
      attr_reader :ability, :mode_choice

      def initialize(ability:, choice:)
        super(actor: choice.actor, event: ability.event)
        @ability = ability
        @mode_choice = choice
      end

      def requires_original_player? = true
      def controller = @ability.controller
      def chooser = controller
      def prompt = @mode_choice.respond_to?(:prompt) ? @mode_choice.prompt : "Choose a mode."

      # The modes the card offers, when it lists them: `choices` (which may leave out modes that can't be chosen now),
      # else `modes` as a hash or array. 700.2a: a mode that needs a target can't be chosen when it has no legal target.
      def modes
        listed = @mode_choice.respond_to?(:choices) ? @mode_choice.choices : @mode_choice.modes
        listed = listed.keys if listed.is_a?(Hash)
        return [] if @mode_choice.respond_to?(:choices) && listed.empty?
        return if listed.nil? || listed.empty?

        listed.to_a.select { |mode| targetable_mode?(mode) }
      end

      def choices = modes.to_a

      private

      def targetable_mode?(mode)
        return true unless @mode_choice.respond_to?(:target_choice_for)

        choice = @mode_choice.target_choice_for(mode)
        return true unless choice

        choice.trigger_controller = controller
        choice.choices.any? || choice.target_choices.min.zero?
      end

      public

      # No mode (every mode needs a target and none is legal) leaves the trigger off the stack.
      def resolve!(mode: nil)
        return if mode.nil? && modes.to_a.empty?
        raise ArgumentError, "Unknown mode #{mode.inspect}" if mode.nil? || (modes && !modes.include?(mode))

        @ability.choose_mode!(mode, @mode_choice)
        game.place_trigger!(@ability)
      end

      # Skipping the mode (the test harness's "no answer") takes the card's `default_mode` if it names one. Otherwise
      # the trigger stays off the stack and nothing happens.
      def decline!
        resolve!(mode: @mode_choice.default_mode) if @mode_choice.respond_to?(:default_mode)
      end
    end
  end
end
