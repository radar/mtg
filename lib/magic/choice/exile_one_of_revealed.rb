module Magic
  class Choice
    # "You choose one of those cards. That player exiles it. If an instant or sorcery card is exiled this way, you may
    # cast it for as long as you control ~, and mana of any type can be spent to cast that spell." (Taster of Wares.)
    # The actor's controller picks (`resolve!(target: card)`); the actor is the permanent the permission is tied to.
    class ExileOneOfRevealed < Magic::Choice
      attr_reader :player, :cards

      def initialize(actor:, player:, cards:)
        super(actor: actor)
        @player = player
        @cards = cards.to_a
      end

      def choices = cards
      def prompt = "Choose a revealed card to exile"

      def resolve!(target: nil, card: nil)
        card ||= target
        raise ArgumentError, "#{card&.name.inspect} is not a valid choice" unless choices.include?(card)

        card.exile!
        return unless card.type?("Instant") || card.type?("Sorcery")

        game.play_permissions.grant_while_controlling(card:, player: controller, permanent: actor, any_mana: true)
      end
    end
  end
end
