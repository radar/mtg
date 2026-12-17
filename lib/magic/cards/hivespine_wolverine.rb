module Magic
  module Cards
    HivespineWolverine = Creature("Hivespine Wolverine") do
      cost generic: 3, green: 2
      creature_type("Elemental Wolverine")
      power 5
      toughness 4
    end

    class HivespineWolverine < Creature
      # When this creature enters, choose one -- put a +1/+1 counter on target creature you control; this
      # creature fights target creature token; or destroy target artifact or enchantment.
      class EntersTrigger < TriggeredAbility::EnterTheBattlefield
        class TargetChoice < Magic::Choice::Targeted
          def initialize(actor:, mode:)
            @mode = mode
            super(actor: actor)
          end

          def choices
            case @mode
            when :counter then battlefield.controlled_by(controller).creatures
            when :fight then battlefield.creatures.select(&:token?) - [actor]
            when :destroy then battlefield.by_any_type("Artifact", "Enchantment")
            end
          end

          def choice_amount = 1

          def resolve!(target:)
            case @mode
            when :counter then add_counter("+1/+1", to: target)
            when :fight then actor.fights!(target)
            when :destroy then destroy(target)
            end
          end
        end

        class ModeChoice < Magic::Choice
          def choices = %i[counter fight destroy]

          # Every mode targets; the target is announced with the mode (700.2b, 603.3d).
          def target_choice_for(mode) = TargetChoice.new(actor:, mode:)
        end

        include TriggeredAbility::Modal

        def mode_choice = ModeChoice.new(actor:)
      end

      def etb_triggers = [EntersTrigger]
    end
  end
end
