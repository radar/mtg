module Magic
  class Choice
    # "Look at the top card of your library. If it's a <type> card, you may reveal it and put it into your
    # hand. If you don't put the card into your hand, you may put it into your graveyard."
    #
    # resolve!(target:) reveals the top card and puts it into your hand (it must match the filter).
    # resolve!(to_graveyard: true) puts it into your graveyard. Declining leaves it on top.
    class LookAtTopCardToHandOrGraveyard < LookAtTopCards
      def initialize(actor:, filter:)
        super(actor: actor, amount: 1, filter: filter)
      end

      def resolve!(target: nil, to_graveyard: false)
        raise ArgumentError, "#{target.name} is not a valid choice" if target && !choices.include?(target)

        card = looked_at.first
        return unless card

        if target
          reveal_cards [target]
          target.move_to_hand!
        elsif to_graveyard
          card.move_to_graveyard!
        end
      end
    end
  end
end
