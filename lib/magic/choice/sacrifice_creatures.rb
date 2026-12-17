module Magic
  class Choice
    class SacrificeCreatures < SimultaneousSacrifice
      def prompt = "Sacrifice #{amount} #{amount == 1 ? "creature" : "creatures"}."
      def choices = player.creatures.to_a
    end
  end
end
