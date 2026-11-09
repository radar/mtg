# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Extort": whenever you cast a spell, you may pay {W/B} to drain each opponent for 1.
      class Extort < Data.define
        include Rule

        LINE = /\AExtort\.?\z/i

        def self.parse(line)
          new if LINE.match(line)
        end

        def kinds = Rule::PERMANENT_KINDS
        def hook = :event_handlers
        def handled_event = "Events::SpellCast"
        def class_reference = "TriggeredAbility::Extort"
      end
    end
  end
end
