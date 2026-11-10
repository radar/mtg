module Magic
  class Choice
    # "Look at the top N cards of your library. You may put a land card from among them onto
    # the battlefield tapped. If you don't, put a card from among them into your hand. Put the
    # rest on the bottom of your library in a random order."
    #
    # resolve!(target:) puts a land target onto the battlefield tapped, or any other target into
    # your hand. resolve!(target:, to_hand: true) puts a land into your hand instead (declining
    # the land). Without a target, nothing is taken.
    class LookAtTopLandOrCard < LookAtTopCards
      def initialize(actor:, amount:)
        super(actor: actor, amount: amount, filter: nil)
      end

      def resolve!(target: nil, to_hand: false)
        raise ArgumentError, "#{target.name} is not a valid choice" if target && !choices.include?(target)

        if target
          if target.land? && !to_hand
            Permanent.put_onto_battlefield(game: game, card: target, from_zone: target.zone, controller: chooser, enters_tapped: true)
          else
            reveal_cards [target]
            target.move_to_hand!
          end
        end

        (looked_at - [target]).shuffle.each do |card|
          chooser.library.remove(card)
          chooser.library.push(card)
        end
      end
    end
  end
end
