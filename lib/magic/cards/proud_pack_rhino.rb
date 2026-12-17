module Magic
  module Cards
    ProudPackRhino = Creature("Proud Pack-Rhino") do
      cost generic: 2, white: 1
      creature_type "Rhino"
      power 3
      toughness 3
    end

    class ProudPackRhino < Creature
      # When this creature enters, choose one — put a shield counter on target permanent; or proliferate.
      class EntersTrigger < TriggeredAbility::EnterTheBattlefield
        include TriggeredAbility::Modal

        class ShieldChoice < Magic::Choice::Targeted
          def choices = battlefield.permanents

          def choice_amount = 1

          def resolve!(target:)
            add_counter "shield", to: target
          end
        end

        class ModeChoice < Magic::Choice
          def prompt = "Choose one: put a shield counter on target permanent, or proliferate."

          def modes
            {
              shield: "Put a shield counter on target permanent",
              proliferate: "Proliferate"
            }
          end

          # The shield mode's target is announced with the mode; the ShieldChoice adds the counter on resolution.
          def target_choice_for(mode) = (ShieldChoice.new(actor:) if mode == :shield)

          def resolve!(mode:)
            raise "Invalid mode chosen for Proud Pack-Rhino: #{mode}" unless mode == :proliferate

            proliferate
          end
        end

        def mode_choice = ModeChoice.new(actor:)
      end

      def etb_triggers = [EntersTrigger]
    end
  end
end
