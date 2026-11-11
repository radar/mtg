module Magic
  class Choice
    # "As this enters, choose a color." Stores the answer on the permanent's card (`Card#chosen_color`).
    class ChooseColorForPermanent < Color
      COLORS = %i[white blue black red green].freeze

      def choices = COLORS

      def resolve!(color:)
        raise ArgumentError, "#{color} is not a color" unless COLORS.include?(color)

        actor.card.chosen_color = color
      end
    end
  end
end
