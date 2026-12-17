module Magic
  class Choice
    # Rule 603.3b: a player controlling two or more simultaneously triggered abilities
    # chooses the order to put them on the stack in. Only reached for 2+ triggers --
    # Stack#add_choice auto-resolves a single choice, so a lone trigger skips the
    # choice entirely (see Game#put_pending_triggers_on_stack!).
    class OrderTriggers < Targeted
      def requires_original_player? = true

      attr_reader :triggers

      def initialize(player:, triggers:)
        @player = player
        @triggers = triggers
        super(actor: player)
      end

      def targets? = false
      def controller = @player
      def chooser = @player
      def choices = triggers
      def choice_amount = 1

      def resolve!(target:)
        raise ArgumentError, "Choose a waiting trigger" unless triggers.include?(target) && game.pending_triggers.include?(target)

        game.place_trigger!(target)
      end
    end
  end
end
