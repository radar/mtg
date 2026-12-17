module Magic
  module Cards
    FlareOfMalice = Instant("Flare of Malice") do
      cost generic: 2, black: 2
    end

    class FlareOfMalice < Instant
      # "You may sacrifice a nontoken black creature rather than pay this spell's mana cost."
      def alternative_cost = Costs::SacrificeCreatureAlternativeCost.new(color: :black)

      # The permanents an opponent may sacrifice: those among their creatures and planeswalkers with the greatest mana value.
      class SacrificeChoice < Magic::Choice::SimultaneousSacrifice
        def prompt = "Sacrifice a creature or planeswalker with the greatest mana value among them."

        def choices
          candidates = player.permanents.select { _1.creature? || _1.planeswalker? }
          greatest = candidates.map(&:mana_value).max
          candidates.select { _1.mana_value == greatest }
        end
      end

      def resolve!
        SacrificeChoice.each_player(actor: self, players: game.opponents(controller))
      end
    end
  end
end
