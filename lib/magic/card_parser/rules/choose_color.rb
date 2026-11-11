# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "As ~ enters, choose a color." The choice is stored on the card (`chosen_color`) for
      # abilities that refer to "the chosen color" (Shimmerwilds Growth).
      class ChooseColor
        include Rule

        LINE = /\AAs ~ enters(?: the battlefield)?, choose a color\.?\z/i

        def self.parse(line) = LINE.match?(line) ? new : nil

        def kinds = PERMANENT_KINDS
        def hook = :etb_triggers
        def class_base_name = "ChooseColorTrigger"

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility::EnterTheBattlefield
              def call
                game.choices.add(Magic::Choice::ChooseColorForPermanent.new(actor: actor))
              end
            end
          RUBY
        end
      end
    end
  end
end
