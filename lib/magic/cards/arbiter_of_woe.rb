module Magic
  module Cards
    ArbiterOfWoe = Creature("Arbiter of Woe") do
      cost generic: 4, black: 2
      creature_type("Demon")
      keywords :flying
      power 5
      toughness 4
    end

    class ArbiterOfWoe < Creature
      # Sacrifice a creature as an additional cost to cast this card.
      def additional_costs
        [Costs::Sacrifice.new(self, (controller || owner).creatures)]
      end

      class EntersTrigger < TriggeredAbility::EnterTheBattlefield
        class DiscardChoice < Magic::Choice::Discard
          def initialize(trigger:, player:)
            super(actor: trigger.actor, player: player)
            @trigger = trigger
          end

          def chooser_departed! = @trigger.choose_discard

          def resolve!(card: nil, cards: nil)
            selected = cards || [card]
            raise ArgumentError, "Choose one card in hand" unless selected.one? && player.hand.include?(selected.first)

            @trigger.choose_discard(selected.first)
          end
        end

        def call
          @pending = (game.turn_order - [controller]).select { _1.hand.any? }
          @discards = []
          choose_discard
        end

        def choose_discard(card = nil)
          @discards << card if card
          @pending.reject!(&:lost?)
          if (player = @pending.shift)
            return game.add_choice(DiscardChoice.new(trigger: self, player: player))
          end

          @discards.reject { _1.owner.lost? }.each { _1.discard!(by: controller) }
          game.opponents(controller).each { lose_life(_1, 2) }
          draw_card
          gain_life(2)
        end
      end

      def etb_triggers = [EntersTrigger]
    end
  end
end
