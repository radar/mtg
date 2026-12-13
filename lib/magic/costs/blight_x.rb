module Magic
  module Costs
    # "As an additional cost to cast this spell, blight X. X can't be greater than the greatest
    # toughness among creatures you control." Paid with `Cast#pay_blight_x(creature, x)`; X is
    # remembered on the spell's card as `x_blighted` for its effect to read.
    class BlightX
      attr_reader :source

      def initialize(source)
        @source = source
      end

      def can_pay?(player) = Magic::Choice::Blight.possible?(player, source.game)

      def maximum(player) = player.creatures.map(&:toughness).max.to_i

      # Two questions: which creature, then X.
      def question(player, id: :cost)
        if @chosen_creature
          Questions::Number.new(id: [*Array(id), :x], prompt: "Choose X for blight X", min: 0, max: maximum(player))
        else
          Questions::PickOne.new(id:, prompt: "Choose a creature to blight X", options: player.creatures.to_a)
        end
      end

      def pay_answer(player, answer)
        return @chosen_creature = answer unless @chosen_creature

        creature = @chosen_creature
        @chosen_creature = nil
        pay(player:, payment: [creature, answer])
      end

      def awaiting_answer? = !@chosen_creature.nil?

      def pay(player:, payment:)
        creature, x = payment
        raise "#{creature&.name} isn't a creature #{player.inspect} controls" unless creature&.creature? && creature.controller == player
        raise "X must be between 0 and #{maximum(player)}" unless x.between?(0, maximum(player))

        creature.add_counter(Counters::Minus1Minus1, amount: x) if x.positive?
        source.x_blighted = x
      end

      def finalize!(_player)
      end
    end
  end
end
