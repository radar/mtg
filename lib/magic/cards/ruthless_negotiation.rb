module Magic
  module Cards
    class RuthlessNegotiation < Sorcery
      card_name "Ruthless Negotiation"
      cost black: 1
      flashback Costs::Mana.new(generic: 4, black: 1)

      class ExileChoice < Magic::Choice
        def initialize(actor:, player:)
          super(actor: actor)
          @player = player
        end

        def chooser = @player

        def choices = @player.hand.cards.to_a

        def resolve!(card:)
          raise ArgumentError, "#{card.name} is not in hand" unless choices.include?(card)

          exile_target(card)
          draw_card if actor.origin_zone&.graveyard?
        end
      end

      def target_choices = game.opponents(controller)

      # Target opponent exiles a card from their hand. If this spell was cast from a graveyard, draw a card.
      def resolve!(target:)
        if target.hand.any?
          game.choices.add(ExileChoice.new(actor: self, player: target))
        elsif origin_zone&.graveyard?
          draw_card
        end
      end
    end
  end
end
