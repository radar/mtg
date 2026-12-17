module Magic
  class Choice
    # 115.7d-f. Supply the entire final list for simultaneous changes
    # (including swaps), or change just one slot by index.
    class CopyTargets < Magic::Choice::Targeted
      def initialize(actor:, copies:)
        super(actor: actor)
        @copies = copies
      end

      # The copy announces its final targets only after validation.
      def targets? = false
      def copy = @copies.first
      def chooser = copy.controller
      def controller = copy.controller
      def original_targets = copy.targets.dup
      def choice_amount = original_targets.size
      def choices_for(index) = copy.choices_for(index)
      def choices = choices_for(0)

      def resolve!(target: nil, index: 0, targets: nil)
        unless targets
          raise ArgumentError, "Unknown target slot" unless index.is_a?(Integer) && index.between?(0, choice_amount - 1)
          targets = original_targets
          targets[index] = target
        end
        copy.retarget!(targets)
        decline!
      end

      def decline!
        copy.put_on_stack!
        game.choices.add(self.class.new(actor: actor, copies: @copies.drop(1))) if @copies.size > 1
      end
    end
  end
end
