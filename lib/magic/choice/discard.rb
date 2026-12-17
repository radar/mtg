module Magic
  class Choice
    class Discard < Magic::Choice
      def requires_original_player? = true

      attr_reader :player, :cards, :amount

      def chooser = player

      # `actor` is optional (nil by default) for existing callers that never subclass
      # this to run a follow-up effect ("discard a card. If you do, X") and so never
      # need `game`/`controller`/`trigger_effect` on the choice itself.
      #
      # `amount` is how many cards the player must discard in all (the cleanup step: down to
      # maximum hand size). They may answer with up to that many at a time (`cards:`); whatever
      # is left over is asked for again.
      #
      # `caused_by` is the player controlling the spell or ability that makes `player` discard (by default the
      # actor's controller), for "if an opponent causes you to discard ~" (`Card#discarded_by_opponent!`).
      def initialize(player:, actor: nil, amount: 1, caused_by: nil)
        @actor = actor
        @player = player
        @cards = player.hand
        @amount = amount
        @caused_by = caused_by || (actor.controller if actor.respond_to?(:controller))
      end

      def prompt
        noun = amount == 1 ? "card" : "cards"
        "Discard #{amount} #{noun}"
      end

      def resolve!(card: nil, cards: nil)
        chosen = cards || [card]
        raise ArgumentError, "Choose between 1 and #{amount} cards to discard." unless chosen.any? && chosen.size <= amount
        raise ArgumentError, "Choose different cards to discard." unless chosen.uniq.size == chosen.size

        raise ArgumentError, "Choose cards in hand" unless chosen.all? { player.hand.include?(_1) }

        chosen.each { dispose(_1) }
        remaining = amount - chosen.size
        player.game.add_choice(self.class.new(player: player, actor: @actor, amount: remaining, caused_by: @caused_by)) if remaining.positive?
      end

      private

      # What happens to each chosen card; `Choice::ExileFromHand` exiles it instead.
      def dispose(card) = card.discarded_by_opponent!(@caused_by) || card.move_to_graveyard!
    end
  end
end
