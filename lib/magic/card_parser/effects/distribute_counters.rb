# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Distribute two +1/+1 counters among one or two target creatures." (Throw a Line) and "Distribute three +1/+1
      # counters among one, two, or three target creatures, then double the number of +1/+1 counters on each of those
      # creatures." (Biogenic Upgrade). The targets and the division are chosen on casting (rule 601.2d), as
      # `a.targeting(a, b, distribution: { a => 2, b => 1 })` (`Actions::DividedTargeting`; one target takes them all,
      # and, in `Actions::Cast#targeting`, as many targets as counters take one each, so those need no distribution). The spell gets
      # `divided_amount`, `max_divided_targets` and `resolve!(distribution:)`. A target that left the battlefield is
      # skipped.
      class DistributeCounters < Data.define(:amount, :max_targets, :double)
        include Effect

        MAX = { "one or two" => 2, "one, two, or three" => 3 }.freeze
        LINE = %r{\ADistribute (?<amount>\w+) \+1/\+1 counters among (?<among>one or two|one, two,? or three) target creatures(?<double>,? then double the number of \+1/\+1 counters on each of those creatures)?\.?\z}i

        def self.parse(text)
          return unless (m = LINE.match(text))

          amount = Number.parse(m[:amount])
          return unless amount.is_a?(Integer)

          new(amount:, max_targets: MAX.fetch(m[:among].downcase.sub(", two or", ", two, or")), double: !m[:double].nil?)
        end

        def divided? = true
        def target_choices = "battlefield.creatures"
        def definitions = "def divided_amount = #{amount}\n\ndef max_divided_targets = #{max_targets}\n"

        def resolve_call
          lines = ["chosen = distribution.reject { |creature, _| creature.zone.nil? }"]
          lines << "chosen.each { |creature, amount| add_counter \"+1/+1\", to: creature, amount: }"
          if double
            lines << "chosen.each_key { |creature| add_counter \"+1/+1\", to: creature, amount: creature.counters.of_type(Counters::Plus1Plus1).count }"
          end
          lines.join("\n")
        end
      end
    end
  end
end
