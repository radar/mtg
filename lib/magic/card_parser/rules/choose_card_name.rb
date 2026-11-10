# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "As ~ enters, choose a card name." (Disruptor Flute) The answer is stored on the permanent
      # (`chosen_card_name`) for static abilities such as `ChosenNameCostIncrease`.
      class ChooseCardName < Data.define
        include Rule

        LINE = /\AAs ~ enters(?: the battlefield)?, choose a card name\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :etb_triggers
        def class_base_name = "ChooseCardNameTrigger"

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility::EnterTheBattlefield
              def call
                game.choices.add(Magic::Choice::ChooseCardNameForPermanent.new(actor: actor))
              end
            end
          RUBY
        end
      end
    end
  end
end
