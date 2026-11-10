module Magic
  class Choice
    # "Add one mana of any color." as a spell or ability effect: the actor's controller picks the color when the
    # effect resolves. Answer with `game.resolve_choice!(color: :red)`.
    class AddManaOfAnyColor < Color
      def prompt = "Choose a color of mana to add."

      def resolve!(color:)
        raise ArgumentError, "Invalid color #{color.inspect}" unless Mana::COLORS.include?(color)

        controller.add_mana(color => 1)
      end
    end
  end
end
