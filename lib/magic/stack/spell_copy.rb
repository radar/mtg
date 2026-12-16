module Magic
  class Stack
    # A copy of a spell or ability on the stack (rule 707.10). It sits above the original, can be responded to or
    # countered, and resolves by reproducing the original's effect with its own targets. It is not a card: it never
    # changes zone and ceases to exist when it leaves the stack.
    #
    # `receiver` is whatever `CopyEffect.resolve!` accepts: a spell card, an ability, or a stand-in object.
    class SpellCopy
      include Actions::ResolutionTargets

      attr_reader :receiver, :targets, :controller

      def initialize(receiver:, targets:, controller:)
        @receiver = receiver
        remember_targets(targets)
        @controller = controller
      end

      def name
        "Copy of #{receiver.respond_to?(:name) ? receiver.name : receiver.class.name}"
      end

      def game
        controller.game
      end

      def resolve!
        legal = legal_targets_at_resolution(receiver) do |target, index|
          if receiver.respond_to?(:target_choices)
            pools = receiver.method(:target_choices).arity == 1 ? receiver.target_choices(controller) : receiver.target_choices
            next false unless (index ? pools[index] : pools)&.include?(target)
          end
          source = receiver.is_a?(Ability) ? receiver.source : receiver
          Targetable.targetable_by?(target, source: source, controller: controller, spell: !receiver.is_a?(Ability))
        end
        return if targets.any? && legal.none?

        Magic::CopyEffect.resolve!(receiver, targets: legal)
      end

      # Already removed from the stack by `Stack#counter!`; a copy has nowhere to go.
      def countered!
      end

      def exile!
      end
    end
  end
end
