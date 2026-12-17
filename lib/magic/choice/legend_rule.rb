module Magic
  class Choice
    # Rule 704.5j: a player controlling two or more legendary permanents with the same
    # name chooses one of them to keep and puts the rest into their owners' graveyards.
    class LegendRule < Targeted
      def requires_original_player? = true

      attr_reader :permanents

      def initialize(player:, permanents:, actions:)
        @actions = actions
        @player = player
        @permanents = permanents
        super(actor: player)
      end

      def targets? = false
      def controller = @player
      def chooser = @player
      def choices = permanents
      def choice_amount = 1

      def resolve!(target:)
        @actions.keep!(permanents, target)
      end
    end
  end
end
