module Magic
  class Choice
    # 101.4. Ask in active-player order. Keep all objects on the
    # battlefield until the last decision, including forced selections.
    class SimultaneousSacrifice < Choice
      attr_reader :player, :amount, :selected

      def self.each_player(actor:, amount: 1, players: actor.game.turn_order)
        return unless amount.positive?

        new(actor: actor, amount: amount, players: players).advance!
      end

      def initialize(actor:, amount: 1, players: [], player: nil)
        super(actor: actor)
        @player = player
        @amount = amount
        @remaining = game.turn_order & players
        @selected = {}
      end

      def chooser = player
      def requires_original_player? = true
      def targets? = false
      def choice_amount = amount
      def ask_for_single? = false

      def advance!
        while (@player = @remaining.shift)
          next if player.lost?

          options = choices.to_a.dup
          next if options.empty?
          return game.choices.add(self) if options.size > amount || (amount == 1 && ask_for_single?)

          selected[player] = options
        end
        selected.delete_if { |owner, _| owner.lost? }
        selected.each { |owner, group| group.select! { _1.zone&.battlefield? && _1.controller == owner } }
        Permanent.move_together(selected.values.flatten, &:sacrifice!)
        after_sacrifices
      end

      def resolve!(sacrifices: nil, targets: nil, target: nil, sacrifice: nil)
        chosen = Array(sacrifices || targets || target || sacrifice)
        unless chosen.size == amount && chosen.uniq.size == amount && (chosen - choices.to_a).empty?
          raise ArgumentError, "Choose exactly #{amount} eligible permanents"
        end

        selected[player] = chosen.dup
        advance!
      end

      def decline! = resolve!(sacrifices: choices.first(amount))
      def after_sacrifices; end
    end
  end
end
