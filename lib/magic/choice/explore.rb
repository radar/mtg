module Magic
  class Choice
    # "<Permanent> explores" (rule 701.44a): its controller reveals the top card of their library. A land goes to their
    # hand. Otherwise (a nonland card, or no card at all) the permanent gets a +1/+1 counter, if it is still on the
    # battlefield, and the player may put the revealed card into their graveyard: `game.resolve_choice!` puts it there,
    # `game.skip_choice!` leaves it on top. `Events::PermanentExplored` follows once that is settled (701.44b), carrying
    # the revealed card (nil when the library was empty).
    #
    # "It explores, then it explores again" / "it explores X times" is `times:`: each explore starts once the previous
    # one (and its graveyard choice) is done.
    #
    # "Each Merfolk creature you control explores" is `Choice::Explore.each`: one permanent at a time, in order
    # (701.44d), each after the previous one is done.
    #
    #   Choice::Explore.add(game:, actor: creature)
    #   Choice::Explore.add(game:, actor: creature, times: 2)
    #   Choice::Explore.each(game:, actors: creatures)
    class Explore < May
      attr_reader :card, :times, :rest

      def self.each(game:, actors:)
        first, *rest = actors.to_a
        add(game:, actor: first, rest:) if first
      end

      def self.add(game:, actor:, times: 1, rest: [])
        return each(game:, actors: rest) if times < 1 # "explores X times" with X = 0

        player = actor.controller
        top = player.library.first
        actor.trigger_effect(:reveal_cards, target: [top]) if top

        if top&.land?
          actor.trigger_effect(:move_card_zone, from: top.zone, target: top, to: player.hand)
          return explored(game, actor, top, times, rest)
        end

        if actor.zone&.battlefield?
          actor.trigger_effect(:add_counter, counter_type: "+1/+1", target: actor, amount: 1)
        end
        return explored(game, actor, nil, times, rest) unless top

        game.add_choice(new(actor:, card: top, times:, rest:))
      end

      # 701.44b, then the next explore: the same permanent again, or the next one of `each`.
      def self.explored(game, actor, card, times, rest)
        game.notify!(Events::PermanentExplored.new(permanent: actor, card:))
        if times > 1
          add(game:, actor:, times: times - 1, rest:)
        else
          each(game:, actors: rest)
        end
      end

      def initialize(actor:, card:, times: 1, rest: [])
        @card = card
        @times = times
        @rest = rest
        super(actor:)
      end

      def prompt = "Put #{card.name} into your graveyard?"

      def resolve!
        actor.trigger_effect(:move_card_zone, from: card.zone, target: card, to: chooser.graveyard) if card.zone&.library?
        self.class.explored(game, actor, card, times, rest)
      end

      def decline! = self.class.explored(game, actor, card, times, rest)
    end
  end
end
