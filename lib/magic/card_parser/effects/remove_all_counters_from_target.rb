# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Remove all counters from target creature." (Perfect Intimidation, a mode). Every counter of every kind
      # goes, one `remove_counters` call per kind so replacement effects and events still apply.
      class RemoveAllCountersFromTarget < Data.define
        include Effect

        LINE = /\ARemove all counters from target creature\.?\z/i

        def self.parse(text)
          new if LINE.match(text)
        end

        def target_choices = "battlefield.creatures"

        def resolve_call
          "target.counters.map(&:class).tally.each { |kind, count| remove_counters kind, from: target, amount: count }"
        end
      end
    end
  end
end
