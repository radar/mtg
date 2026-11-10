module Magic
  class Choice
    # "Target opponent may put a creature card from their hand onto the battlefield." `player` decides (not the
    # spell's controller) and may decline (`game.skip_choice!`) or pick one card (`game.resolve_choice!(targets: card)`).
    class PutFromHandOntoBattlefield < Magic::Choice
      attr_reader :player

      def initialize(actor:, player:, type: :creature)
        super(actor: actor)
        @player = player
        @type = type
      end

      def chooser = player

      def choices = player.hand.select { _1.public_send(:"#{@type}?") }

      def upto = 1

      def may? = true

      def prompt = "You may put a #{@type} card from your hand onto the battlefield."

      def decline!
      end

      def resolve!(targets: [])
        targets = Array(targets).uniq
        invalid = targets - choices
        raise ArgumentError, "#{invalid.map(&:name).join(', ')} can't be put onto the battlefield" if invalid.any?
        raise ArgumentError, "can put at most 1 card onto the battlefield" if targets.size > 1

        targets.each do |card|
          Permanent.put_onto_battlefield(game: game, card: card, from_zone: card.zone, controller: player)
        end
      end
    end
  end
end
