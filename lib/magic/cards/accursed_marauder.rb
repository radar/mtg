module Magic
  module Cards
    AccursedMarauder = Creature("Accursed Marauder") do
      cost generic: 1, black: 1
      creature_type "Zombie Warrior"
      power 2
      toughness 1
    end

    class AccursedMarauder < Creature
      # Each player picks in turn order (101.4), then every chosen creature is sacrificed at once. A player who
      # leaves before their pick is skipped; declining sacrifices the first legal option.
      class SacrificeChoice < Magic::Choice::SimultaneousSacrifice
        def prompt = "Choose a nontoken creature you control to sacrifice."
        def choices = battlefield.controlled_by(player).creatures.reject(&:token?)
      end

      # "When this creature enters, each player sacrifices a nontoken creature of their choice."
      class EntersTrigger < TriggeredAbility::EnterTheBattlefield
        def call
          SacrificeChoice.each_player(actor: actor)
        end
      end

      def etb_triggers = [EntersTrigger]
    end
  end
end
