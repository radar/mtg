module Magic
  class Choice
    # "... then you may return a <type> card from among them to your hand." `cards` are the
    # cards the earlier part of the effect put somewhere (milled cards, say); the player may
    # take one that passes `filter`, or none. `count: 2` is "up to two": answer with `targets: [...]`.
    # `required: true` ("then return an instant or sorcery card from your graveyard") makes taking one mandatory
    # whenever there is one to take.
    class ReturnFromAmong < Choice
      attr_reader :cards, :count

      def initialize(actor:, cards:, filter:, count: 1, required: false)
        @cards = cards.to_a
        @count = count
        @required = required
        # Applied now, not kept: a lambda can't be copied with Marshal, which arena does to games.
        @choices = @cards.select(&filter)
        super(actor: actor)
      end

      attr_reader :choices

      def resolve!(target: nil, targets: nil)
        chosen = targets ? targets.to_a : [target].compact
        raise ArgumentError, "at most #{count} cards may be chosen" if chosen.size > count
        raise ArgumentError, "a card must be chosen" if @required && chosen.empty? && choices.any?

        invalid = chosen.reject { choices.include?(_1) }
        raise ArgumentError, "#{invalid.first.name} is not a valid choice" if invalid.any?

        chosen.each { put(_1) }
      end

      private

      def put(card) = card.move_to_hand!
    end
  end
end
