module Magic
  class Stack
    class Choices < SimpleDelegator
      # The owning Stack, so a choice added straight through `game.choices.add` (most cards do) still reaches the
      # stack's observer.
      attr_accessor :stack

      def add(choice)
        if stack&.game&.multiplayer? && choice.respond_to?(:chooser) && choice.chooser&.lost?
          choice = stack.departure_choice(choice, choice.chooser)
          return unless choice
        end
        unshift(choice)
        stack&.observer&.added(choice)
        choice
      end
    end
  end
end
