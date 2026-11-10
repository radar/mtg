# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Double the number of +1/+1 counters on ~." / "... on enchanted creature." /
      # "... on each creature you control." Adds as many counters as it already has.
      # "... on each creature that had a +1/+1 counter put on it this way" (Fangs of Kalonia) is the one target
      # of the "Put a +1/+1 counter on target creature" before it.
      class DoubleCounters < Data.define(:counter_type, :who, :targets)
        include Effect

        LINE = %r{\ADouble the number of (?<type>[+-]1/[+-]1|[a-z]+) counters on (?:(?<self>~)|(?<attached>enchanted|equipped) creature|(?<that>that creature|it|each creature that had an? [+-]1/[+-]1 counter put on it this way)|(?<each>#{AddCounters::EACH}))\.?\z}i

        def self.parse(text)
          return unless (m = LINE.match(text))

          Magic::Counters[m[:type].downcase] # raises for an unknown counter type
          who, targets = if m[:self] then [:self, THIS]
                         elsif m[:that] then [:self, "target"] # the target of an earlier effect ("Put a +1/+1 counter on target creature, then double ... on that creature")
                         elsif m[:attached] then [:self, "#{THIS}.attached_to"]
                         else [:each, AddCounters.each_targets(m)]
                         end
          new(counter_type: m[:type], who:, targets:)
        rescue RuntimeError => e
          raise unless e.message.start_with?("Unknown counter type")
        end

        def earlier_target? = targets == "target"

        def resolve_call
          type = "Counters[#{counter_type.inspect}]"
          if who == :self
            "add_counter #{counter_type.inspect}, to: #{targets}, amount: #{targets}.counters.of_type(#{type}).count"
          else
            "#{targets}.each { add_counter #{counter_type.inspect}, to: _1, amount: _1.counters.of_type(#{type}).count }"
          end
        end
      end
    end
  end
end
