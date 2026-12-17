module Magic
  module Zones
    class Command < Zone
      def add(card, _index = 0)
        return if card.token?

        super
        card.game.subscribe(card) if card.event_handlers.values.any? { _1.respond_to?(:works_from_command_zone?) && _1.works_from_command_zone? }
      end

      def remove(card)
        super
        return unless card.is_a?(Magic::Card)
        card.game.unsubscribe(card) if card.event_handlers.any?
      end

      def command?
        true
      end
    end
  end
end
