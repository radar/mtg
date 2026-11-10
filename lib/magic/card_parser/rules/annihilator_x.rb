# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "~ has annihilator X, where X is the number of +1/+1 counters on it." (Ulamog, the Defiler). A computed N: the
      # trigger is a `TriggeredAbility::Annihilator` subclass whose `instance_amounts` adds the count to any
      # separately granted instances of the keyword (702.86b).
      class AnnihilatorX < Data.define(:count)
        include Rule

        LINE = /\A~ has annihilator X, where X is (?<where>[^.]+?)\.?\z/i

        def self.parse(line)
          return unless (m = LINE.match(line))

          count = Count.parse(m[:where], this: "actor") or return
          new(count:)
        end

        def kinds = %i[creature]
        def hook = :event_handlers
        def handled_event = "Events::CreatureAttacked"
        def class_base_name = "AnnihilatorXTrigger"

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility::Annihilator
              def instance_amounts = [#{count}] + super
            end
          RUBY
        end
      end
    end
  end
end
