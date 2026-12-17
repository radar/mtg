module Magic
  module Cards
    ThrivingHeath = Card("Thriving Heath") do
      type T::Land

      enters_tapped
    end

    class ThrivingHeath < Card
      class ColorChoice < Magic::Choice::Color
        COLORS = %i[blue black red green]

        def prompt = "Choose a color other than white. Thriving Heath taps for white or the chosen color."

        def resolve!(color:)
          raise "Invalid color chosen for Thriving Heath" unless COLORS.include?(color)

          actor.card.chosen_color = color
        end
      end

      def entry_choice(permanent) = ColorChoice.new(actor: permanent)

      class ManaAbility < Magic::TapManaAbility
        def choices
          [:white, source.card.chosen_color].compact
        end
      end

      def activated_abilities = [ManaAbility]
    end
  end
end
