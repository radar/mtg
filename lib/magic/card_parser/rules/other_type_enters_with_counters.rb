# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Each other Angel you control enters with an additional +1/+1 counter on it for each Angel you already control."
      # (Giada, Font of Hope) -> an `AdditionalCountersForEntering` static ability, applied as the permanent enters. The
      # count leaves out the entering permanent but includes ~ (an Angel itself).
      class OtherTypeEntersWithCounters < Data.define(:type)
        include Rule

        LINE = /\AEach other (?<type>[A-Z][\w-]*) you control enters with an additional \+1\/\+1 counter on it for each (?<again>[A-Z][\w-]*) you already control\.?\z/

        def self.parse(line)
          return unless (m = LINE.match(line))
          return unless m[:type] == m[:again] && Magic::Types::Creatures.values.include?(m[:type])

          new(type: m[:type])
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "EntryCounters"

        def class_source(name)
          <<~RUBY
            class #{name} < Abilities::Static::AdditionalCountersForEntering
              def additional_counters_for_entering(permanent)
                return 0 if permanent == source || permanent.controller != controller || !permanent.type?(#{type.inspect})

                controller.permanents.count { _1 != permanent && _1.type?(#{type.inspect}) }
              end
            end
          RUBY
        end
      end
    end
  end
end
