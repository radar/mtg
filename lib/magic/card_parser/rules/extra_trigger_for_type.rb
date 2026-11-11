# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "If a triggered ability of another Elemental you control triggers, it triggers an additional time."
      # (Twinflame Travelers): a TriggeredAbilityDoubler for other permanents of one creature type you control.
      class ExtraTriggerForType < Data.define(:type)
        include Rule

        LINE = /\AIf a triggered ability of another (?<type>[A-Z][\w-]*) you control triggers, it triggers an additional time\.?\z/

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(type: m[:type])
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "TriggersAdditionalTime"

        def class_source(name)
          <<~RUBY
            class #{name} < Abilities::Static::TriggeredAbilityDoubler
              def doubles_trigger_for?(permanent, _event) = permanent != source && permanent.controller == controller && permanent.type?(#{type.inspect})
            end
          RUBY
        end
      end
    end
  end
end
