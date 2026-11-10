module Magic
  class Choice
    # "Discard any number of cards, then investigate twice for each card discarded this way."
    # The player discards any number of cards from hand (answer with `cards: [...]`, or
    # `skip_choice!` for none); for each one, `per_card` tokens of `token` are created.
    class DiscardAnyNumber < Choice
      attr_reader :token, :per_card

      def initialize(actor:, token:, per_card: 1)
        @token = token
        @per_card = per_card
        super(actor: actor)
      end

      def chooser = controller

      def choices = hand.cards.to_a

      def prompt = "Discard any number of cards"

      def resolve!(cards:)
        cards = Array(cards)
        invalid = cards.reject { choices.include?(_1) }
        raise ArgumentError, "#{invalid.first.name} is not in hand" if invalid.any?

        cards.each(&:move_to_graveyard!)
        amount = cards.size * per_card
        actor.create_token(token: token, amount: amount) if amount.positive?
      end
    end
  end
end
