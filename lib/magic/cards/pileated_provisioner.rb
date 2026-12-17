module Magic
  module Cards
    PileatedProvisioner = Creature("Pileated Provisioner") do
      cost generic: 4, white: 1
      creature_type("Bird Scout")
      keywords :flying
      power 3
      toughness 4
    end

    class PileatedProvisioner < Creature
      # When this creature enters, put a +1/+1 counter on target creature you control without flying.
      class EntersTrigger < TriggeredAbility::EnterTheBattlefield
        class CounterChoice < Magic::Choice::Targeted
          def choices = battlefield.controlled_by(controller).creatures.reject(&:flying?)

          def choice_amount = 1

          def resolve!(target:)
            add_counter("+1/+1", to: target)
          end
        end

        def target_choice = CounterChoice.new(actor: actor)
      end

      def etb_triggers = [EntersTrigger]
    end
  end
end
