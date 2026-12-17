module Magic
  module Cards
    GolgariFindbroker = Creature("Golgari Findbroker") do
      cost "{B}{B}{G}{G}"
      creature_type "Elf Shaman"
      power 3
      toughness 4
    end

    class GolgariFindbroker < Creature
      class ReturnChoice < Magic::Choice::Targeted
        def prompt = "Return target permanent card from your graveyard to your hand."

        def choices
          controller.graveyard.cards.permanents
        end

        def choice_amount
          1
        end

        def resolve!(target:)
          target.move_to_hand!
        end
      end

      class ETB < TriggeredAbility::EnterTheBattlefield
        def target_choice = ReturnChoice.new(actor: actor)
      end

      def etb_triggers = [ETB]
    end
  end
end
