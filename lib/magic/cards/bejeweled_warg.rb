module Magic
  module Cards
    BejeweledWarg = Creature("Bejeweled Warg") do
      cost generic: 1, green: 1
      creature_type("Wolf")
      keywords :trample
      power 3
      toughness 2
    end

    class BejeweledWarg < Creature
      # "choose one -- Put a +1/+1 counter on target Wolf you control. / Create a Treasure token."
      class WolfChoice < Magic::Choice::Targeted
        def choices = controller.creatures.select { _1.type?("Wolf") }
        def choice_amount = 1
        def resolve!(target:) = add_counter("+1/+1", to: target)
      end

      class ModeChoice < Magic::Choice
        def modes
          {
            counter: "Put a +1/+1 counter on target Wolf you control",
            treasure: "Create a Treasure token"
          }
        end

        # The counter mode's target Wolf is announced with the mode (700.2b, 603.3d).
        def target_choice_for(mode) = (WolfChoice.new(actor:) if mode == :counter)

        def resolve!(mode:)
          raise "Invalid mode chosen for Bejeweled Warg: #{mode}" unless mode == :treasure

          create_token(token: Tokens::Treasure)
        end
      end

      class CombatDamageTrigger < TriggeredAbility
        include TriggeredAbility::Modal

        def should_perform?
          event.combat? && event.source == actor && event.target.player?
        end

        def mode_choice = ModeChoice.new(actor:)
      end

      def event_handlers = { Events::DamageDealt => CombatDamageTrigger }
    end
  end
end
