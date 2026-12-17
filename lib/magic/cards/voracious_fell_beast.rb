module Magic
  module Cards
    VoraciousFellBeast = Creature("Voracious Fell Beast") do
      cost generic: 4, black: 2
      creature_type "Drake Beast"
      keywords :flying
      power 4
      toughness 4
    end

    class VoraciousFellBeast < Creature
      # "Each opponent sacrifices a creature of their choice. Create a Food token for each creature sacrificed this way."
      # Each opponent chooses in turn order (not a target), then the chosen creatures are sacrificed together (101.4).
      # Skipping picks the first creature. The Food goes to the Beast's controller.
      class SacrificeChoice < Magic::Choice::SimultaneousSacrifice
        def prompt = "Sacrifice a creature."
        def choices = battlefield.controlled_by(player).creatures

        def after_sacrifices
          count = selected.values.sum(&:size)
          create_token(token: Tokens::Food, controller: actor.controller, amount: count) if count.positive?
        end
      end

      class EntersTrigger < TriggeredAbility::EnterTheBattlefield
        def call
          SacrificeChoice.each_player(actor: actor, players: game.opponents(controller))
        end
      end

      def etb_triggers = [EntersTrigger]
    end
  end
end
