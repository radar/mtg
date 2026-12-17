module Magic
  module Cards
    GleamingSplendor = Enchantment("Gleaming Splendor") do
      cost generic: 1, white: 1
    end

    class GleamingSplendor < Enchantment
      # "Whenever an opponent draws their second card each turn, you create a Treasure token."
      class SecondCardDrawTrigger < TriggeredAbility
        def should_perform?
          opponents.include?(event.player) &&
            game.current_turn.events.count { |e| e.is_a?(Events::CardDraw) && e.player == event.player } == 2
        end

        def call
          create_token(token:Tokens::Treasure, controller: controller)
        end
      end

      def event_handlers = super.merge({ Events::CardDraw => SecondCardDrawTrigger }) { |_, old, new| [*old, *new] }

      # "{2}{W}: Two target players each draw a card." Two different players (115.3), so in a two-player game both
      # are targeted. A player who has hexproof can't be chosen, and then the ability can't be activated.
      class DrawAbility < Magic::ActivatedAbility
        costs "{2}{W}"

        def multi_target? = true
        def target_choices = [game.players, game.players]
        def valid_targets?(*targets) = targets.size == 2 && targets.uniq.size == 2 && super

        def resolve!(targets:)
          targets.each { |player| draw_card(player: player) }
        end
      end

      def activated_abilities = [DrawAbility]
    end
  end
end
