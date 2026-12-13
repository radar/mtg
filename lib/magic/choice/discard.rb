module Magic
  class Choice
    class Discard < Magic::Choice
      attr_reader :player, :cards, :amount

      def chooser = player

      # `actor` is optional (nil by default) for existing callers that never subclass
      # this to run a follow-up effect ("discard a card. If you do, X") and so never
      # need `game`/`controller`/`trigger_effect` on the choice itself.
      #
      # `amount` is how many cards the player must discard in all (the cleanup step: down to
      # maximum hand size). They may answer with up to that many at a time (`cards:`); whatever
      # is left over is asked for again.
      def initialize(player:, actor: nil, amount: 1)
        @actor = actor
        @player = player
        @cards = player.hand
        @amount = amount
      end

      def prompt
        noun = amount == 1 ? "card" : "cards"
        "Discard #{amount} #{noun}"
      end

      # What a `Question` offers (`Choice::Asking`): the cards in hand.
      def card_choices = player.hand.cards.to_a
      def cards_choices = card_choices

      def resolve!(card: nil, cards: nil)
        chosen = cards || [card]
        raise ArgumentError, "Choose between 1 and #{amount} cards to discard." unless chosen.any? && chosen.size <= amount
        raise ArgumentError, "Choose different cards to discard." unless chosen.uniq.size == chosen.size

        chosen.each(&:move_to_graveyard!)
        remaining = amount - chosen.size
        player.game.add_choice(self.class.new(player: player, actor: @actor, amount: remaining)) if remaining.positive?
      end

      private

      # One card at least, up to `amount` at a time (the rest is asked again).
      def pick_range(keyword, _required)
        size = options_for(keyword).size
        [1, size].min..[amount, size].min
      end
    end
  end
end
