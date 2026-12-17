module Magic
  module Cards
    DepthDefiler = Creature("Depth Defiler") do
      cost generic: 3, blue: 2
      creature_type "Eldrazi"
      power 3
      toughness 5
      keywords :devoid
      kicker_cost colorless: 1
    end

    class DepthDefiler < Creature
      # "Return target creature to its owner's hand."
      class BounceChoice < Magic::Choice::Targeted
        def choices = battlefield.creatures

        def choice_amount = 1

        def decline!
          resolve!(target: choices.first)
        end

        def resolve!(target:)
          bounce(target)
        end
      end

      # "Target player draws two cards, then discards a card."
      class LootChoice < Magic::Choice::Targeted
        def choices = game.players

        def choice_amount = 1

        def decline!
          resolve!(target: controller)
        end

        def resolve!(target:)
          draw_cards(2, player: target)
          game.add_choice(Magic::Choice::Discard.new(actor: actor, player: target)) if target.hand.any?
        end
      end

      class ModeChoice < Magic::Choice
        BOUNCE = :bounce
        LOOT = :loot

        def prompt = "Choose one: return target creature to its owner's hand, or target player draws two cards, then discards a card."

        def choices = [BOUNCE, LOOT]

        # Mandatory: skipping takes the first mode.
        def default_mode = BOUNCE

        # Each mode has a target, announced with the mode (700.2b, 603.3d).
        def target_choice_for(mode) = (mode == BOUNCE ? BounceChoice : LootChoice).new(actor:)
      end

      # Kicked: both modes, so both targets are announced at once.
      class BothChoice < Magic::Choice::TargetRoles
        def pools = [BounceChoice.new(actor:).choices, LootChoice.new(actor:).choices]

        def resolve!(targets:)
          creature, player = targets
          BounceChoice.new(actor:).resolve!(target: creature) if creature
          LootChoice.new(actor:).resolve!(target: player) if player
        end
      end

      # "When you cast this spell, choose one. If it was kicked, choose both instead." The modes and targets are chosen
      # as the trigger goes on the stack (700.2b).
      class CastTrigger < TriggeredAbility::CastThisSpell
        include TriggeredAbility::Modal

        def kicked? = spell.kicker_cost.paid?
        def mode_chosen? = kicked? || super
        def mode_choice = ModeChoice.new(actor:)

        def target_choice
          return super unless kicked?

          both = BothChoice.new(actor:)
          # A mode with no legal target can't be chosen (700.2a), so only the other one happens.
          return both if both.choices.any?

          [BounceChoice.new(actor:), LootChoice.new(actor:)].find { _1.choices.any? }
        end
      end

      def cast_triggers = [CastTrigger]
    end
  end
end
