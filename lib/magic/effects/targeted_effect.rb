module Magic
  module Effects
    class TargetedEffect < Effect
      class InvalidTarget < StandardError; end;

      attr_reader :source, :target

      def initialize(source:, target:)
        @source = source
        @target = target
      end

      # Protection: damage from a source the target is protected from is prevented.
      def damage_prevented?
        return false if damage_cant_be_prevented?

        return true if target.respond_to?(:prevents_damage?) && target.prevents_damage?
        return true if damage_prevented_by_static_ability?
        return true if damage_prevented_to_target_by_static_ability?
        return true if damage_kind_prevented_by_static_ability?
        return false unless target.respond_to?(:protected_from?)

        origin = source.respond_to?(:colors) ? source : (source.source if source.respond_to?(:source))
        !origin.nil? && target.protected_from?(origin)
      end

      def damage_cant_be_prevented?
        return true if game.current_turn&.damage_cant_be_prevented?

        game.battlefield.static_abilities.any? { _1.respond_to?(:damage_cant_be_prevented?) && _1.damage_cant_be_prevented? }
      end

      # A battlefield static ability may answer `prevents_damage_from?(source)` ("Prevent all damage that would be
      # dealt by that creature for as long as this Saga remains on the battlefield").
      def damage_prevented_by_static_ability?
        origin = source.respond_to?(:colors) ? source : (source.source if source.respond_to?(:source))
        return false if origin.nil? || !respond_to?(:game) || game.nil?

        game.battlefield.static_abilities.any? { _1.respond_to?(:prevents_damage_from?) && _1.prevents_damage_from?(origin) }
      end

      # A battlefield static ability may answer `prevents_damage_to?(target)` ("Prevent all damage that would be dealt
      # to this creature").
      def damage_prevented_to_target_by_static_ability?
        return false unless respond_to?(:game) && game

        game.battlefield.static_abilities.any? { _1.respond_to?(:prevents_damage_to?) && _1.prevents_damage_to?(target) }
      end

      # `Effects::DealCombatDamage` overrides this; every other damage is noncombat damage.
      def combat_damage? = false

      # Static abilities that prevent only combat or only noncombat damage: `prevents_combat_damage_to?(target)` /
      # `prevents_combat_damage_from?(source)` (Fog Bank) and `prevents_noncombat_damage_to?(target)` /
      # `prevents_noncombat_damage_from?(source)` (Crystal Barricade).
      def damage_kind_prevented_by_static_ability?
        return false unless respond_to?(:game) && game

        kind = combat_damage? ? "combat" : "noncombat"
        origin = source.respond_to?(:colors) ? source : (source.source if source.respond_to?(:source))
        game.battlefield.static_abilities.any? do |ability|
          (ability.respond_to?(:"prevents_#{kind}_damage_to?") && ability.public_send(:"prevents_#{kind}_damage_to?", target)) ||
            (!origin.nil? && ability.respond_to?(:"prevents_#{kind}_damage_from?") && ability.public_send(:"prevents_#{kind}_damage_from?", origin))
        end
      end
    end
  end
end
