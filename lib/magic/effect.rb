module Magic
  class Effect
    attr_reader :source, :targets, :choices, :then_do

    class InvalidTarget < StandardError; end;

    def initialize(source:, targets: [], target: nil)
      @source = source
      @targets = [*targets] + [*target]
    end

    def to_s
      inspect
    end

    def game
      source.game
    end

    def controller
      # The turn's draw is an effect with the player as its source.
      source.is_a?(Magic::Player) ? source : source.controller
    end

    def requires_targets?
      false
    end

    def target
      raise "Ambigious target, as there is more than one" if targets.count > 1

      targets.first
    end

    # A copy of this effect with a different amount. Replacement effects that double or halve an
    # effect use this so everything else the original specified carries over.
    def with_amount(amount)
      dup.tap { |effect| effect.amount = amount }
    end

    # The same, for the damage dealt (`DealDamage`, `DealCombatDamage`): damage doublers and triplers use it.
    def with_damage(damage)
      dup.tap { |effect| effect.damage = damage }
    end

    protected

    attr_writer :amount, :damage

    public

    # 120.3–4. Apply prevention before producing damage results or events.
    def deal_damage_to_target!(target, damage)
      return false unless damage.positive?
      if target.respond_to?(:use_shield_counter!) && target.use_shield_counter!
        return false unless damage_cant_be_prevented?
      end

      infect = source.respond_to?(:infect?) && source.infect?
      if target.player? && infect
        source.trigger_effect(:add_counter, counter_type: "poison", target: target, amount: damage)
      elsif target.creature? && (infect || (source.respond_to?(:wither?) && source.wither?))
        target.add_counter(Counters::Minus1Minus1, amount: damage)
      else
        target.take_damage(damage)
      end
      if target.creature? && source.respond_to?(:deathtouch?) && source.deathtouch?
        target.mark_for_death!
      end
      if source.respond_to?(:lifelink?) && source.lifelink?
        game.record_lifelink!(source, controller, damage)
      end
      true
    end

    def multiple_targets?
      targets > 1
    end
  end
end
