module Magic
  module Actions
    class ActivateManaAbility < ActivateAbility
      def uses_priority?
        false
      end

      def perform
        record_activation!
        game.notify!(Events::AbilityActivated.new(ability: ability, player: player))
        resolve!
      end


      def choose(color)
        ability.choose(color)
      end

      private

      # Which colour (or combination) to add, when the ability offers more than one, before its costs.
      def questions
        choices = ability.choices
        color = choices.length > 1 ? [Questions::PickOne.new(id: :color, prompt: "Choose the mana to add", options: choices)] : []
        [*color, *super]
      end

      def apply_answer(question, answer)
        return super unless question.id == :color

        choose(answer)
      end
    end
  end
end
