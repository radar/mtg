# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Permanents you control have "Whenever one or more +1/+1 counters are put on this permanent, put an additional
      # +1/+1 counter on it. This ability triggers only once each turn."" (Cursed Wombat) The granted ability belongs to
      # the permanent that got the counters (`event.permanent`) and is tracked once per turn for each such permanent.
      class AdditionalCounterForPermanents < Data.define
        include Rule

        LINE = /\APermanents you control have "Whenever one or more \+1\/\+1 counters are put on (?:this permanent|~), put an additional \+1\/\+1 counter on it\. This ability triggers only once each turn\."\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :event_handlers
        def class_base_name = "AdditionalCounterTrigger"
        def handled_event = "Events::CounterAddedToPermanent"

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility::OncePerTurn
              def should_perform?
                event.permanent.controller == controller && Counters[event.counter_type] == Counters::Plus1Plus1
              end

              def call
                add_counter("+1/+1", to: event.permanent)
              end

              private

              # Each source grants its own copy of the ability (CR 113.2c), so the once-per-turn key includes the source.
              def triggered_this_turn?
                event.permanent.triggered_once_this_turn?([self.class, actor])
              end

              def mark_triggered_this_turn!
                event.permanent.trigger_once_this_turn!([self.class, actor])
              end
            end
          RUBY
        end
      end
    end
  end
end
