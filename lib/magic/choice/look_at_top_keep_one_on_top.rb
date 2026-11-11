module Magic
  class Choice
    # "Look at the top three cards of your library. You may put one of those cards back on top of your library. Put the
    # rest into your graveyard." (Gutless Plunderer). Answer with `game.resolve_choice!(target: card)` to keep that card
    # on top; `game.skip_choice!` keeps none. Either way the rest go to the graveyard.
    class LookAtTopKeepOneOnTop < Magic::Choice::May
      attr_reader :choices

      def initialize(actor:, amount:)
        super(actor: actor)
        @choices = chooser.library.first(amount)
      end

      def resolve!(target: nil)
        raise ArgumentError, "#{target.name} is not a valid choice" if target && !choices.include?(target)

        (choices - [target]).each(&:move_to_graveyard!)
      end

      def decline!
        resolve!
      end
    end
  end
end
