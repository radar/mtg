module Magic
  class Choice
    # "Exile the top two cards of your library, then choose one of them. You may play that card this turn."
    # (Party Thrasher.) `cards` are the exiled cards; the player picks one (`resolve!(target: card)`) and may
    # play it until end of turn. The other stays in exile, unplayable.
    class PlayOneOfExiled < Choice
      attr_reader :cards

      # `until_next_turn: true` is "Until the end of your next turn, you may play that card." (End-Blaze Epiphany).
      def initialize(actor:, cards:, until_next_turn: false)
        @cards = cards.to_a
        @until_next_turn = until_next_turn
        super(actor: actor)
      end

      def choices = cards

      def resolve!(target:)
        raise ArgumentError, "#{target.name} is not a valid choice" unless choices.include?(target)

        if @until_next_turn
          game.play_permissions.grant_until_end_of_next_turn(card: target, player: controller)
        else
          game.play_permissions.grant_until_end_of_turn(card: target, player: controller)
        end
      end
    end
  end
end
