# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "As ~ enters, choose a card name." (Disruptor Flute) The answer is stored on the permanent
      # (`chosen_card_name`) for static abilities such as `ChosenNameCostIncrease`.
      #
      # "As ~ enters, look at an opponent's hand, then choose any card name." (Sorcerous Spyglass): the engine keeps no
      # hidden information, so looking at the hand does nothing of its own; the name is chosen the same way.
      class ChooseCardName < Data.define
        include Rule

        LINE = /\AAs ~ enters(?: the battlefield)?, (?:look at an opponent's hand, then )?choose (?:a|any) card name\.?\z/i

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
