module Magic
  module Cards
    SilentHallcreeper = Creature("Silent Hallcreeper") do
      cost generic: 1, blue: 1
      type T::Enchantment, T::Creature, *creature_types("Horror")
      power 1
      toughness 1
    end

    class SilentHallcreeper < Creature
      # "This creature can't be blocked."
      def can_be_blocked?(_) = false

      # "This creature becomes a copy of another target creature you control."
      class CopyChoice < Magic::Choice::Targeted
        def choices = controller.creatures.reject { |creature| creature.equal?(actor) }

        def choice_amount = 1

        def resolve!(target:)
          actor.copied_card = target.copiable_card
          actor.apply_continuous_effects!
        end
      end

      class ModeChoice < Magic::Choice
        COUNTERS = :counters
        DRAW = :draw
        COPY = :copy
        MODES = [COUNTERS, DRAW, COPY].freeze

        def choices
          MODES.reject { |mode| actor.mode_chosen?(mode) || (mode == COPY && copy_targets.empty?) }
        end

        # Chosen as the trigger is put on the stack (700.2b); it stays chosen even if the ability is countered.
        def mode_chosen!(mode) = actor.choose_mode!(mode)

        def resolve!(mode:)
          case mode
          when COUNTERS
            add_counter("+1/+1", to: actor, amount: 2)
          when DRAW
            controller.draw!
          end
        end

        # The copy mode's target is announced with the mode (603.3d).
        def target_choice_for(mode) = (CopyChoice.new(actor:) if mode == COPY)

        private

        def copy_targets = controller.creatures.reject { |creature| creature.equal?(actor) }
      end

      # "Whenever this creature deals combat damage to a player, choose one that hasn't been chosen."
      class CombatDamageTrigger < TriggeredAbility
        def should_perform?
          event.source == actor && event.target.player?
        end

        include TriggeredAbility::Modal

        def mode_choice = ModeChoice.new(actor:)
      end

      def event_handlers
        { Events::CombatDamageDealt => CombatDamageTrigger }
      end
    end
  end
end
