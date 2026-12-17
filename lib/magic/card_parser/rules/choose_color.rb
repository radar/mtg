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
        # 614.12: made as it enters (`Permanent.enter`), not by a trigger.
        def body_source = "def entry_choice(actor) = Magic::Choice::ChooseColorForPermanent.new(actor: actor)\n"
      end
    end
  end
end
