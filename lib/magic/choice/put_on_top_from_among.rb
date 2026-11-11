module Magic
  class Choice
    # "... then you may put a creature or land card from among the milled cards on top of your library." Same choice as
    # ReturnFromAmong, but the chosen card goes back on top of its owner's library instead of into hand.
    class PutOnTopFromAmong < ReturnFromAmong
      private

      def put(card) = card.move_zone!(to: card.owner.library)
    end
  end
end
