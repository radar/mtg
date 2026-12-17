module Magic
  module Cards
    BrashTaunter = Creature("Brash Taunter") do
      creature_type "Goblin"
      cost generic: 4, red: 1
      power 1
      toughness 1
      keywords :indestructible
    end

    class BrashTaunter < Creature
      class OpponentDamageChoice < Magic::Choice::TargetOpponent
        def initialize(actor:, damage:)
          @damage = damage
          super(actor: actor)
        end

        def resolve!(target:)
          deal_damage(@damage, to: target)
        end
      end

      class DamageDealtTrigger < TriggeredAbility
        def should_perform? = event.target == actor

        def target_choice = OpponentDamageChoice.new(actor:, damage: event.damage)
      end

      class FightAbility < ActivatedAbility
        costs "{2}{R}, {T}"

        def target_choices
          game.battlefield.creatures.except(source)
        end

        def resolve!(target:)
          source.deal_damage(source.power, to: target)
          target.deal_damage(target.power, to: source)
        end
      end

      def event_handlers
        { Events::DamageDealt => DamageDealtTrigger }
      end

      def activated_abilities = [FightAbility]
    end
  end
end
