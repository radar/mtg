module Magic
  class Choice
    # "Put N cards from your hand on top of your library in any order." Answer with `targets:` listed top
    # first. Not a target; declining puts the first cards of the hand back.
    class PutBackFromHand < Magic::Choice::Targeted
      def initialize(actor:, amount: 2)
        super(actor:)
        @amount = amount
      end

      def targets? = false

      def choices = controller.hand.cards.to_a

      def choice_amount = [@amount, controller.hand.cards.size].min

      def prompt = "Put #{@amount} cards from your hand on top of your library in any order (top card first)."

      def resolve!(targets:)
        targets = Array(targets)
        raise ArgumentError, "Choose #{choice_amount} different cards." unless targets.size == choice_amount && targets.uniq.size == targets.size
        raise ArgumentError, "Choose cards from your hand." unless targets.all? { controller.hand.cards.include?(_1) }

        targets.reverse_each do |card|
          controller.hand.remove(card)
          controller.library.add(card)
        end
      end

      def decline!
        resolve!(targets: choices.first(choice_amount))
      end
    end
  end
end
