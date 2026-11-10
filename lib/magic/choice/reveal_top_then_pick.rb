module Magic
  class Choice
    # "Reveal the top N cards of your library. You may put a <filter> card from among them into your hand. Put the
    # rest into your graveyard." The cards are revealed when the choice is created. Answer with
    # `game.resolve_choice!(target: card)`; `game.skip_choice!` takes none. Either way the rest go to the graveyard,
    # and the effects after this sentence run (the generated subclass's `resolve!` runs them after `super`).
    class RevealTopThenPick < Magic::Choice::May
      attr_reader :revealed, :choices

      def initialize(actor:, amount:, filter:)
        super(actor: actor)
        @revealed = chooser.library.first(amount)
        reveal_cards revealed
        # Applied now, not kept: a lambda can't be copied with Marshal, which arena does to games.
        @choices = revealed.select(&filter)
      end

      def resolve!(target: nil)
        raise ArgumentError, "#{target.name} is not a valid choice" if target && !choices.include?(target)

        target&.move_to_hand!
        (revealed - [target]).each(&:move_to_graveyard!)
      end

      def decline!
        resolve!
      end
    end
  end
end
