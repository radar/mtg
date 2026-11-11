# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Choose a creature type. Return all creature cards of the chosen type from your graveyard to the battlefield."
      # (Bloodline Bidding)
      class ReturnChosenTypeFromGraveyard
        include Effect

        LINE = /\AChoose a creature type\. Return all creature cards of the chosen type from your graveyard to the battlefield\.?\z/i

        def self.parse(text)
          new if LINE.match(text)
        end

        def choice_base = "Magic::Choice::ReturnChosenTypeFromGraveyard"
        def choice_class_name = "ReturnTypeChoice"
        def choice_args = nil
      end
    end
  end
end
