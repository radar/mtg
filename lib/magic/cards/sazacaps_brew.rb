module Magic
  module Cards
    class SazacapsBrew < Instant
      card_name "Sazacap's Brew"
      cost generic: 1, red: 1
      gift :tapped_fish

      # As an additional cost to cast this spell, discard a card.
      def additional_costs
        [Costs::Discard.new(controller)]
      end

      def multi_target? = true

      def target_choices
        pools = [game.players]
        pools << battlefield.controlled_by(controller).creatures if gift_promised?
        pools
      end

      # Target player draws two cards. If the gift was promised, target creature you control gets +2/+0
      # until end of turn.
      def resolve!(targets:)
        draw_cards(2, player: targets.first) if targets.first
        pump(targets[1], 2, 0) if gift_promised? && targets[1]
      end
    end
  end
end
