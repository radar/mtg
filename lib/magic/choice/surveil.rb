module Magic
  class Choice
    class Surveil < Choice
      attr_reader :player, :amount

      def initialize(actor:, amount: 1)
        @actor = actor
        @amount = amount
        super(actor: actor)
      end

      def choices
        chooser.library.first(amount)
      end

      # The cards for the graveyard first, then the order of the rest on top (`Choice::Asking`).
      def questions(answers = {})
        graveyard = Questions::PickMany.new(id: :graveyard, prompt: "Surveil #{amount}: choose the cards to put into your graveyard.", options: choices, min: 0, max: choices.size)
        return [[:graveyard, graveyard]] unless answers.key?(:graveyard)

        [[:graveyard, graveyard], [:top, Questions::Order.new(id: :top, prompt: "Order the cards left on top, top first.", options: choices - answers[:graveyard])]]
      end

      def resolve!(graveyard: [], top: [])
        chooser.surveil(amount:, graveyard:, top:)
      end
    end
  end
end
