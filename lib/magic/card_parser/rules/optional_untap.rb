# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "You may choose not to untap ~ during your untap step." Marks the card (`may_choose_not_to_untap?`); the
      # controller opts out by setting `Permanent#choose_not_to_untap` before the untap step. The default is to untap.
      class OptionalUntap < Data.define
        include Rule

        def self.parse(line)
          new if line.match?(/\AYou may choose not to untap (?:~|this creature|this artifact|this land) during your untap step\.?\z/i)
        end

        def kinds = PERMANENT_KINDS
        def body_source = "def may_choose_not_to_untap? = true\n"
      end
    end
  end
end
