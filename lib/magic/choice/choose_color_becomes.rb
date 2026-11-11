module Magic
  class Choice
    # "Choose a color. ~ becomes the chosen color." (Puca's Eye): the acting permanent becomes that color for good.
    class ChooseColorBecomes < Color
      COLORS = %i[white blue black red green].freeze

      def choices = COLORS

      def resolve!(color:)
        raise ArgumentError, "#{color} is not a color" unless COLORS.include?(color)

        actor.change_colors!([color], until_eot: false)
        actor.apply_continuous_effects!
      end
    end
  end
end
