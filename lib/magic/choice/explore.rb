module Magic
  class Choice
    # "<Permanent> explores" (rule 701.44a): its controller reveals the top card of their library. A land goes to their
    # hand. Otherwise (a nonland card, or no card at all) the permanent gets a +1/+1 counter, if it is still on the
    # battlefield, and the player may put the revealed card into their graveyard: `game.resolve_choice!` puts it there,
    # `game.skip_choice!` leaves it on top. `Events::PermanentExplored` follows once that is settled (701.44b).
    #
    #   Choice::Explore.add(game:, actor: creature)
    class Explore < May
      attr_reader :card

      def self.add(game:, actor:)
        player = actor.controller
        top = player.library.first
        actor.trigger_effect(:reveal_cards, target: [top]) if top

        if top&.land?
          actor.trigger_effect(:move_card_zone, from: top.zone, target: top, to: player.hand)
          return explored(game, actor)
        end

        if actor.zone&.battlefield?
          actor.trigger_effect(:add_counter, counter_type: "+1/+1", target: actor, amount: 1)
        end
        return explored(game, actor) unless top

        game.add_choice(new(actor:, card: top))
      end

      def self.explored(game, actor) = game.notify!(Events::PermanentExplored.new(permanent: actor))

      def initialize(actor:, card:)
        @card = card
        super(actor:)
      end

      def prompt = "Put #{card.name} into your graveyard?"

      def resolve!
        actor.trigger_effect(:move_card_zone, from: card.zone, target: card, to: chooser.graveyard) if card.zone&.library?
        self.class.explored(game, actor)
      end

      def decline! = self.class.explored(game, actor)
    end
  end
end
