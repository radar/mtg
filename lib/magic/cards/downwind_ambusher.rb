module Magic
  module Cards
    DownwindAmbusher = Creature("Downwind Ambusher") do
      cost generic: 3, black: 1
      creature_type("Skunk Assassin")
      keywords :flash
      power 4
      toughness 2
    end

    class DownwindAmbusher < Creature
      # When this creature enters, choose one -- target creature an opponent controls gets -1/-1 until end of
      # turn; or destroy target creature an opponent controls that was dealt damage this turn.
      class EntersTrigger < TriggeredAbility::EnterTheBattlefield
        class TargetChoice < Magic::Choice::Targeted
          def initialize(actor:, mode:)
            @mode = mode
            super(actor: actor)
          end

          def choices
            opposing = battlefield.not_controlled_by(controller).creatures
            return opposing unless @mode == :destroy

            damaged = game.current_turn.events.select { _1.is_a?(Events::DamageDealt) }.map(&:target)
            opposing.select { damaged.include?(_1) }
          end

          def choice_amount = 1

          def resolve!(target:)
            if @mode == :shrink
              pump(target, -1, -1)
            else
              destroy(target)
            end
          end
        end

        class ModeChoice < Magic::Choice
          def choices = %i[shrink destroy]

          # Both modes target; the target is announced with the mode (700.2b, 603.3d).
          def target_choice_for(mode) = TargetChoice.new(actor:, mode:)
        end

        include TriggeredAbility::Modal

        def mode_choice = ModeChoice.new(actor:)
      end

      def etb_triggers = [EntersTrigger]
    end
  end
end
