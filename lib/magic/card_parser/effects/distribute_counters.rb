# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Distribute two +1/+1 counters among one or two target creatures." (Throw a Line): several targets chosen on
      # casting, `resolve!(targets:)`. The counters are split as evenly as possible (extra counters go to the first
      # targets), so two counters on two targets is one each and on one target is both.
      class DistributeCounters < Data.define(:amount, :max_targets)
        include Effect

        LINE = %r{\ADistribute (?<amount>\w+) \+1/\+1 counters among one or two target creatures\.?\z}i

        def self.parse(text)
          new(amount: Number.parse($~[:amount]), max_targets: 2) if LINE.match(text)
        end

        def target_choices = "battlefield.creatures"
        def optional_target? = true

        def resolve_call
          <<~RUBY.chomp
            chosen = targets.uniq.first(#{max_targets})
            chosen.each_with_index do |creature, index|
              add_counter "+1/+1", to: creature, amount: #{amount} / chosen.size + (index < #{amount} % chosen.size ? 1 : 0)
            end
          RUBY
        end
      end
    end
  end
end
