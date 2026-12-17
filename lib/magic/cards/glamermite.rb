module Magic
  module Cards
    Glamermite = Creature("Glamermite") do
      cost generic: 2, blue: 1
      creature_type("Faerie Rogue")
      power 2
      toughness 2
      keywords :flash, :flying
    end

    class Glamermite < Creature
      # When this creature enters, choose one — Tap target creature. / Untap target creature.
      class TargetChoice < Magic::Choice::Targeted
        def initialize(actor:, mode:)
          @mode = mode
          super(actor: actor)
        end

        def choices = battlefield.creatures

        def choice_amount = 1

        def resolve!(target:)
          @mode == ModeChoice::TAP ? tap_permanent(target) : target.untap!
        end
      end

      class ModeChoice < Magic::Choice
        TAP = :tap
        UNTAP = :untap

        def choices = [TAP, UNTAP]

        # Both modes target; the target is announced with the mode (700.2b, 603.3d).
        def target_choice_for(mode) = TargetChoice.new(actor:, mode:)
      end

      class ETB < TriggeredAbility::EnterTheBattlefield
        include TriggeredAbility::Modal

        def mode_choice = ModeChoice.new(actor:)
      end

      def etb_triggers = [ETB]
    end
  end
end
