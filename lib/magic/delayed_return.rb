module Magic
  # "Return it to the battlefield under its owner's control at the beginning of the next end step"
  # (optionally tapped, or with counters on it). A game-level listener that unsubscribes once it has
  # fired; cards no longer in exile by then (or tokens) stay where they are.
  #
  #   game.subscribe(DelayedReturn.new(game:, cards: [permanent.card], counters: { "+1/+1" => 1 }))
  #
  # "If it entered under your control, put a +1/+1 counter on <source>": pass `reward_for: player, reward_to: permanent`
  # (and optionally `reward_counter:`). Plain data rather than a lambda, so the game stays marshalable.
  class DelayedReturn
    # `from: :graveyard`: the cards come back from the graveyard instead (Nine-Lives Familiar's dies trigger).
    def initialize(game:, cards:, counters: {}, enters_tapped: false, reward_for: nil, reward_to: nil, reward_counter: "+1/+1", from: :exile)
      @game = game
      @from = from
      @cards = cards
      @counters = counters
      @enters_tapped = enters_tapped
      @reward_for = reward_for
      @reward_to = reward_to
      @reward_counter = reward_counter
    end

    def receive_event(event)
      return unless event.is_a?(Events::BeginningOfEndStep)

      @game.unsubscribe(self)
      @cards.each do |card|
        # A token's "card" is the token itself, which has no zone: it ceased to exist in exile.
        next unless card.respond_to?(:zone)
        next unless @from == :graveyard ? card.zone&.graveyard? : card.zone&.exile?

        # Put onto the battlefield, not cast: "if you cast it" counters (Nine-Lives Familiar) don't apply, and the
        # counters are on it as it enters.
        permanent = Permanent.put_onto_battlefield(game: @game, card:, owner: card.owner, from_zone: card.zone,
                                                   enters_tapped: @enters_tapped, counters: @counters)
        next unless permanent

        reward! if permanent.controller == @reward_for
      end
    end

    private

    def reward!
      return unless @reward_to&.zone&.battlefield?

      @reward_to.add_counter(@reward_counter)
    end
  end
end
