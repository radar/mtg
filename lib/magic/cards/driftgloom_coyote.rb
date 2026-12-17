module Magic
  module Cards
    DriftgloomCoyote = Creature("Driftgloom Coyote") do
      cost generic: 3, white: 2
      creature_type("Elemental Coyote")
      power 3
      toughness 4
    end

    class DriftgloomCoyote < Creature
      # When this creature enters, exile target creature an opponent controls until this creature leaves the
      # battlefield. If that creature had power 2 or less, put a +1/+1 counter on this creature.
      class EntersTrigger < TriggeredAbility::EnterTheBattlefield
        class ExileChoice < Magic::Choice::Targeted
          def choices = battlefield.not_controlled_by(controller).creatures

          def choice_amount = 1

          def resolve!(target:)
            small = target.power <= 2
            actor.exile_until_leaves!(target)
            add_counter("+1/+1", to: actor) if small
          end
        end

        def target_choice = ExileChoice.new(actor: actor)
      end

      # "...until this creature leaves the battlefield": `Permanent#exile_until_leaves!` returns the card as it leaves.
      def etb_triggers = [EntersTrigger]
    end
  end
end
