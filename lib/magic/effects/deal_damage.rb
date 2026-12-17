module Magic
  module Effects
    class DealDamage < TargetedEffect
      attr_reader :damage

      def initialize(damage:, **args)
        @damage = damage
        super(**args)
      end

      def resolve!
        return if damage_prevented?

        excess = excess_damage
        return unless deal_damage_to_target!(target, damage)

        game.notify!(
          Events::DamageDealt.new(
            source: source,
            target: target,
            damage: damage,
            combat: false,
            infect: source.respond_to?(:infect?) && source.infect?,
            excess: excess,
          )
        )
      end

      private

      # Damage beyond what was lethal (toughness minus damage already marked) to a creature.
      def excess_damage
        return 0 unless target.creature? && damage.positive?

        [damage - [target.toughness - target.damage, 0].max, 0].max
      end
    end
  end
end
