module Magic
  module Cards
    TheMuckslingerGang = Creature("The Muckslinger Gang") do
      cost "{1}{B}{R}{G}"
      legendary_creature_type "Goblin Lizard Beast"
      power 3
      toughness 3
    end

    class TheMuckslingerGang < Creature
      # "Each other creature you control gets +3/+3 as long as it's not attacking or blocking."
      class NotInCombatBoost < Abilities::Static::PowerAndToughnessModification
        modify power: 3, toughness: 3

        def applicable_targets
          source.controller.creatures.reject do |creature|
            creature == source || game.current_turn.attacking?(creature) || game.current_turn.blocking?(creature)
          end
        end

        # "Creature spells you control and creature cards you own in any zone other than the battlefield or the stack
        # get +3/+3."
        def outside_battlefield_power_toughness(card)
          applies = card.zone&.stack? ? card.controller == controller : card.owner == controller
          applies ? [3, 3] : [0, 0]
        end
      end

      def static_abilities = [NotInCombatBoost]
    end
  end
end
