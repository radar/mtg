module Magic
  class Choice
    # Declining keeps the original targets on all copies. Accepting lets
    # the controller decide independently for each copy.
    class MayCopyTargets < Magic::Choice::May
      def initialize(actor:, copies:)
        super(actor: actor)
        @copies = copies
      end

      def chooser = @copies.first.controller

      def resolve!
        game.choices.add(CopyTargets.new(actor: actor, copies: @copies))
      end

      def decline!
        @copies.each(&:put_on_stack!)
      end
    end
  end
end
