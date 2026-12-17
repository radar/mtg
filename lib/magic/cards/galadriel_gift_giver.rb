module Magic
  module Cards
    GaladrielGiftGiver = Creature("Galadriel, Gift-Giver") do
      cost generic: 3, green: 2
      legendary_creature_type "Elf Noble"
      power 4
      toughness 4
    end

    class GaladrielGiftGiver < Creature
      # "Whenever Galadriel enters or attacks, choose one --"
      # "Put a +1/+1 counter on another target creature." A real target, so hexproof, shroud and protection apply.
      class CounterChoice < Magic::Choice::Targeted
        def choices = game.battlefield.creatures.reject { _1 == actor }

        def choice_amount = 1

        def resolve!(target:)
          add_counter("+1/+1", to: target)
        end
      end

      class ModeChoice < Magic::Choice
        def modes
          {
            counter: "Put a +1/+1 counter on another target creature",
            food: "Create a Food token",
            treasure: "Create a Treasure token"
          }
        end

        # The counter mode's target is announced with the mode (700.2b, 603.3d).
        def target_choice_for(mode) = (CounterChoice.new(actor:) if mode == :counter)

        def resolve!(mode:)
          case mode
          when :food then create_token(token: Tokens::Food)
          when :treasure then create_token(token: Tokens::Treasure)
          else raise "Invalid mode chosen for Galadriel, Gift-Giver: #{mode}"
          end
        end
      end

      class EntersTrigger < TriggeredAbility::EnterTheBattlefield
        include TriggeredAbility::Modal

        def mode_choice = ModeChoice.new(actor:)
      end

      class AttacksTrigger < TriggeredAbility
        include TriggeredAbility::Modal

        def should_perform? = event.attacker == actor
        def mode_choice = ModeChoice.new(actor:)
      end

      def etb_triggers = [EntersTrigger]

      def event_handlers = { Events::CreatureAttacked => AttacksTrigger }
    end
  end
end
