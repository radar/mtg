# frozen_string_literal: true

module Magic
  class Choice
    # "The owner of target spell or creature puts it on their choice of the top or bottom of their library." The
    # target's owner decides, so that player is the chooser.
    class OwnerTopOrBottom < Magic::Choice
      def requires_original_player? = true

      attr_reader :target, :player

      def chooser = player

      def initialize(actor:, target:)
        super(actor:)
        @target = target
        @player = target.card.owner
      end

      def choices = %i[top bottom]

      def resolve!(position:)
        raise ArgumentError, "choose :top or :bottom" unless choices.include?(position)

        card = target.card
        if target.is_a?(Magic::Permanent)
          game.unsubscribe(target)
          game.battlefield.remove(target)
        else
          game.stack.remove(target)
        end
        card.zone = player.library
        player.library.add(card, position == :top ? 0 : player.library.count)
      end
    end
  end
end
