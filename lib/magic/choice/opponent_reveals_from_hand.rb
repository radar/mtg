module Magic
  class Choice
    # "Target opponent reveals X cards from their hand." `player` picks which cards (`resolve!(cards:)`, exactly
    # `amount`, or their whole hand if it is smaller). The cards are revealed, then the actor's controller picks one
    # to exile (`Choice::ExileOneOfRevealed`).
    class OpponentRevealsFromHand < Magic::Choice
      attr_reader :player, :amount

      def initialize(actor:, player:, amount:)
        super(actor: actor)
        @player = player
        @amount = [amount, player.hand.cards.size].min
      end

      def chooser = player
      def choices = player.hand.cards.to_a
      def prompt = "Reveal #{amount} #{amount == 1 ? "card" : "cards"} from your hand"

      def resolve!(cards:)
        raise ArgumentError, "reveal exactly #{amount} cards" unless cards.size == amount && cards.uniq.size == amount
        raise ArgumentError, "those cards are not all in #{player.name}'s hand" unless cards.all? { choices.include?(_1) }

        game.notify!(Events::CardsRevealed.new(player:, cards:))
        game.add_choice(ExileOneOfRevealed.new(actor:, player:, cards:))
      end
    end
  end
end
