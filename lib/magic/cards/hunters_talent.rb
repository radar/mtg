module Magic
  module Cards
    class HuntersTalent < ClassEnchantment
      card_name "Hunter's Talent"
      cost generic: 1, green: 1
      level_costs 2 => "{1}{G}", 3 => "{3}{G}"

      # When this Class enters, target creature you control deals damage equal to its power to target
      # creature you don't control.
      # Both targets are announced as the trigger goes on the stack (603.3d): `resolve_choice!(targets: [yours,
      # theirs])`. If either is illegal on resolution, no damage is dealt (608.2b).
      class EntersTrigger < TriggeredAbility::EnterTheBattlefield
        class BiteChoice < Magic::Choice::TargetRoles
          def pools = [battlefield.controlled_by(controller).creatures, battlefield.not_controlled_by(controller).creatures]

          def resolve!(targets:)
            biter, victim = targets
            biter.bite!(victim) if biter && victim
          end
        end

        def target_choice = BiteChoice.new(actor:)
      end

      def etb_triggers = [EntersTrigger]

      # Level 2: Whenever you attack, target attacking creature gets +1/+0 and gains trample until end of turn.
      class AttackTrigger < TriggeredAbility::YouAttack
        class PumpChoice < Magic::Choice::Targeted
          def initialize(actor:, attackers:)
            @attackers = attackers
            super(actor: actor)
          end

          def choices = @attackers

          def choice_amount = 1

          def resolve!(target:)
            pump(target, 1, 0)
            give_keyword(target, :trample)
          end
        end

        def should_perform? = actor.level >= 2 && super

        def target_choice = PumpChoice.new(actor: actor, attackers: attackers)
      end

      # Level 3: At the beginning of your end step, if you control a creature with power 4 or greater, draw a card.
      class EndStepTrigger < TriggeredAbility::BeginningOfEndStep
        def should_perform?
          actor.level >= 3 && controllers_end_step? && battlefield.controlled_by(controller).creatures.any? { _1.power >= 4 }
        end

        def call
          draw_card
        end
      end

      def event_handlers
        super.merge(AttackTrigger.handlers).merge(Events::BeginningOfEndStep => EndStepTrigger)
      end
    end
  end
end
