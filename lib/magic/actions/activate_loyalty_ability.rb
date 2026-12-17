module Magic
  module Actions
    class ActivateLoyaltyAbility < Action
      prepend Activation
      include DividedTargeting
      include ResolutionTargets

      attr_reader :ability, :planeswalker, :targets, :x_value

      def initialize(ability:, **args)
        @planeswalker = ability.source
        @ability = ability
        @targets = []
        super(**args)
      end

      def inspect
        "#<Actions::Actions::ActivateLoyaltyAbility planeswalker: #{planeswalker.name}, ability: #{ability.class}>"
      end

      def can_be_activated?(player)
        ability.can_be_activated?(player)
      end

      def name
        ability
      end

      def illegal_reason
        return "#{player.inspect} does not control #{planeswalker.name}" if planeswalker.controller != player
        if !ability.instant_speed? && (reason = sorcery_speed_reason)
        return "loyalty abilities can only be activated at sorcery speed, but #{reason}"
      end

        return "#{planeswalker.name} has already activated a loyalty ability this turn" if activated_this_turn?
        return "#{planeswalker.name} does not have enough loyalty" if planeswalker.loyalty + loyalty_change < 0
      end

      # An ability that divides an amount among its targets ("2 damage divided as you choose among one or two
      # targets", Ral, Leyline Prodigy) defines `divided_amount` and `max_divided_targets`. The division is chosen here,
      # on activation, as `distribution: { target => amount }`; a single target takes the whole amount by default.
      def targeting(*targets, distribution: nil)
        raise "Invalid target specified for #{ability}: #{targets}" if ability.respond_to?(:target_choices) && !ability.valid_targets?(*targets)

        @distribution = divided_distribution(targets, distribution)
        remember_targets(targets)
        self
      end

      def value_for_x(value)
        @x_value = value
        self
      end

      def perform
        planeswalker.change_loyalty!(loyalty_change)
        game.notify!(Events::AbilityActivated.new(ability: ability, player: player, targets: targets))
        game.stack.add(self)
      end

      def loyalty_change
        ability.loyalty_change == :X ? -(x_value.to_i) : ability.loyalty_change
      end

      def controller = player

      def countered!
        game.notify!(Events::AbilityCountered.new(ability: ability, player: player))
      end

      def activated_this_turn?
        game.current_turn.actions.any? do |action|
          action.is_a?(ActivateLoyaltyAbility) && action.planeswalker == planeswalker
        end
      end

      def resolve!
        legal = legal_targets_at_resolution(ability) do |target, index|
          unless ability.respond_to?(:target_choices)
            next false if target.is_a?(Permanent) && !game.battlefield.include?(target)
            next Targetable.targetable_by?(target, source: planeswalker, controller: player, spell: false)
          end
          choices = ability.target_choices
          ability.legal_target?(target, index ? choices[index] : choices)
        end
        return if targets.any? && legal.none?

        pool = { target: legal.first, targets: legal }
        pool[:value_for_x] = x_value if x_value
        pool[:distribution] = @distribution if @distribution
        resolve_with_args(ability, **pool)
      end
    end
  end
end
