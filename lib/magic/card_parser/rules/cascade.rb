# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Cascade" -> a cast trigger.
      class Cascade < Data.define
        include Rule

        def self.parse(line)
          new if line.match?(/\ACascade\.?\z/i)
        end

        def body_source = "def cast_triggers = [TriggeredAbility::Cascade]"
      end
    end
  end
end
