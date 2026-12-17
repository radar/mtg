module Magic
  class TriggeredAbility
    # "When this creature enters, choose one — ..." (700.2b): the mode is chosen as the trigger is put on the stack,
    # before anyone can respond, and so is any target that mode needs (603.3d).
    #
    # Include this in the trigger and define `mode_choice`, a `Choice` whose `resolve!(mode:)` performs that mode.
    # `Game#place_trigger!` asks for the mode with a `Choice::TriggerMode`. If the mode choice defines
    # `target_choice_for(mode)` and returns a `Choice::Targeted`, that target is announced next, and the targeted choice
    # performs the mode when the trigger resolves. Otherwise `resolve!(mode:)` runs on resolution.
    module Modal
      attr_reader :chosen_mode

      # A mode choice that remembers its picks ("choose one that hasn't been chosen") defines `mode_chosen!(mode)`. The
      # mode counts as chosen from now on, even if the ability is later countered.
      def choose_mode!(mode, choice)
        @chosen_mode = mode
        @mode_choice = choice
        choice.mode_chosen!(mode) if choice.respond_to?(:mode_chosen!)
      end

      def mode_chosen? = !@chosen_mode.nil?

      def target_choice
        return unless mode_chosen?

        choice = (@mode_choice || mode_choice)
        choice.target_choice_for(chosen_mode) if choice.respond_to?(:target_choice_for)
      end

      def call
        (@mode_choice || mode_choice).resolve!(mode: chosen_mode)
      end
    end
  end
end
