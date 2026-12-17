module Magic
  module Cards
    ApothecaryStomper = Creature("Apothecary Stomper") do
      cost generic: 4, green: 2
      creature_type("Elephant")
      keywords :vigilance
      power 4
      toughness 4
    end

    class ApothecaryStomper < Creature
      class EntersTrigger < TriggeredAbility::EnterTheBattlefield
        class Mode1 < TriggeredAbility::EnterTheBattlefield
          class TargetChoice < Magic::Choice::Targeted
            def choices
              battlefield.controlled_by(controller).creatures
            end

            def choice_amount = 1

            def resolve!(target:)
              add_counter("+1/+1", to: target, amount: 2)
            end
          end

          def target_choice = TargetChoice.new(actor: actor)
        end

        class Mode2 < TriggeredAbility::EnterTheBattlefield
          def call
            gain_life(4)
          end
        end

        MODES = [Mode1, Mode2].freeze

        class ModeChoice < Magic::Choice
          def initialize(actor:, trigger:)
            super(actor:)
            @trigger = trigger
          end

          def choices = MODES.each_index.to_a

          # A mode whose ability announces a target (`target_choice`) does so with the mode (603.3d).
          def target_choice_for(mode)
            ability = MODES.fetch(mode).new(event: @trigger.event, actor:)
            ability.target_choice if ability.respond_to?(:target_choice)
          end

          def resolve!(mode:)
            MODES.fetch(mode).new(event: @trigger.event, actor:).call
          end
        end

        include TriggeredAbility::Modal

        def mode_choice = ModeChoice.new(actor:, trigger: self)
      end

      def etb_triggers = [EntersTrigger]
    end
  end
end
