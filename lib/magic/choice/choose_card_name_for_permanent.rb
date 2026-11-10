module Magic
  class Choice
    # "As this enters, choose a card name." Stores the answer on the permanent (`Permanent#chosen_card_name`).
    class ChooseCardNameForPermanent < CardName
      def prompt = "Choose a card name."

      def resolve!(choice:)
        actor.chosen_card_name = choice
      end
    end
  end
end
