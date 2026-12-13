module Magic
  class Choice
    # "You may forage. If you do, ..." once the may is accepted: pay a forage (`resolve!(payment:)`, see
    # `Player#forage!`) and run `after_forage`. Subclass it and override `after_forage`.
    class Forage < Magic::Choice
      def possible? = controller.can_forage?

      # Which way to forage (a Food you control, or `:graveyard`), then for `:graveyard` the three cards
      # (`Choice::Asking`).
      def questions(answers = {})
        ways = [*controller.foods, *(:graveyard if controller.graveyard.count >= 3)]
        way = [:way, Questions::PickOne.new(id: :way, prompt: "Forage: sacrifice a Food or exile three cards from your graveyard.", options: ways)]
        return [way] unless answers[:way] == :graveyard

        [way, [:cards, Questions::PickMany.new(id: :cards, prompt: "Choose three cards to exile.", options: controller.graveyard.cards.to_a, min: 3)]]
      end

      def arguments_for(answers)
        { payment: answers[:way] == :graveyard ? answers[:cards] : answers[:way] }
      end

      def resolve!(payment:)
        controller.forage!(payment)
        after_forage
      end

      def after_forage
      end
    end
  end
end
