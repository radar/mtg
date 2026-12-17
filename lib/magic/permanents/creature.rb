module Magic
  module Permanents
    module Creature
      attr_reader :damage

      def inspect
        "#<Magic::Permanent::Creature name:#{card.name} controller:#{controller.name}>"
      end

      def creature?
        type?(T::Creature)
      end

      def mark_for_death!
        @marked_for_death = true
      end

      def clear_deathtouch_damage! = @marked_for_death = false

      def dead?
        @marked_for_death || !alive? || zone.nil?
      end

      # Rules 704.5g and 704.5h. Unlike `dead?`, this ignores toughness 0 and zone,
      # because indestructible permanents survive lethal damage but not 0 toughness.
      def lethally_damaged?
        @marked_for_death || (toughness.positive? && damage >= toughness)
      end

      # Read the actual layer 7b result. Later boosts and switches do not
      # change the base values (613.4b).
      attr_writer :layer_base_stats

      def base_power
        return @layer_base_stats.first if @layer_base_stats
        return copiable_card.base_power if !creature? && copiable_card.respond_to?(:base_power)

        power || 0
      end

      def base_toughness
        return @layer_base_stats.last if @layer_base_stats
        return copiable_card.base_toughness if !creature? && copiable_card.respond_to?(:base_toughness)

        toughness || 0
      end

      def take_damage(damage)
        @damage += damage
      end

      # Rule 701.14: each creature deals damage equal to its power to the other. If
      # either has left the battlefield or stopped being a creature, neither deals damage.
      def fights!(other)
        return unless creature? && zone&.battlefield? && other&.creature? && other.zone&.battlefield?

        # Current power, including anything that changed since continuous effects last applied.
        [self, other].each(&:apply_continuous_effects!)
        my_power, their_power = power, other.power
        deal_damage my_power, to: other if my_power.positive?
        other.deal_damage their_power, to: self if their_power.positive?
      end

      # "Target creature you control deals damage equal to its power to target creature or planeswalker."
      # One-way: `other` deals nothing back. Does nothing if either has left the battlefield.
      def bite!(other)
        return unless creature? && zone&.battlefield? && other&.zone&.battlefield?

        apply_continuous_effects!
        deal_damage power, to: other if power.positive?
      end

      # One-way combat damage (CombatPhase uses it); see #fights! for the keyword action.
      def fight(target, assigned_damage = power)
        trigger_effect(:deal_combat_damage, source: self, target: target, damage: assigned_damage)
      end

      def attacking?
        game.current_turn.attacking?(self)
      end
    end
  end
end
