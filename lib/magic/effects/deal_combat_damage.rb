module Magic
  module Effects
    class DealCombatDamage < TargetedEffect
      attr_reader :damage

      def initialize(damage:, **args)
        super(**args)
        @damage = damage
      end

      def combat_damage? = true

      def resolve!
        return if damage_prevented?
        unless damage_cant_be_prevented?
          return if game.current_turn.combat_damage_prevented_from?(source)
          return if target.respond_to?(:combat_damage_to_prevented_this_turn?) && target.combat_damage_to_prevented_this_turn?
        end
        return unless deal_damage_to_target!(target, damage)

        if game.commander? && target.player? && source.is_a?(Permanent) && source.commander?
          source.commander_cards.each { target.commander_damage[_1] += damage }
        end

        if target.player? && source.has_keyword?(Magic::Keywords::Toxic)
          source.trigger_effect(:add_counter, counter_type: "poison", target: target)
        end

        game.notify!(
          Events::DamageDealt.new(
            source: source,
            target: target,
            damage: damage,
            combat: true,
            infect: source.has_keyword?(Magic::Keywords::INFECT),
          )
        )

        game.notify!(
          Events::CombatDamageDealt.new(
            source: source,
            target: target,
            damage: damage,
          )
        )
      end
    end
  end
end
