# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "If ~ was kicked, it enters with two +1/+1 counters and a trample counter on it and with haste." (Voidpouncer).
      # Counters are added only when the kicker was paid (`kicker_cost.paid?`); "and with <keyword>" is a keyword
      # grant that holds while ~ was kicked. `merge` splits the two parts.
      class KickedEntersWithCounters < Data.define(:counters, :keyword, :part)
        include Rule

        COUNTER = /(?:\w+) [\w+\/-]+ counters?/
        LINE = /\AIf ~ was kicked, it enters with (?<counters>#{COUNTER}(?:,? and #{COUNTER})*) on it(?: and with (?<keyword>\w+))?\.?\z/

        def self.parse(line)
          return unless (m = LINE.match(line))

          counters = m[:counters].split(/,? and /).to_h do |item|
            amount, type = item.split(" ", 3)
            Magic::Counters[type.downcase]
            [type.downcase, Number.parse(amount)]
          end
          return if counters.values.any?(&:nil?)

          new(counters:, keyword: m[:keyword]&.downcase, part: nil)
        rescue RuntimeError => e
          raise unless e.message.start_with?("Unknown counter type")
        end

        def self.merge(rules)
          rules.flat_map do |rule|
            parts = [rule.with(part: :counters)]
            parts << rule.with(part: :keyword) if rule.keyword
            parts
          end
        end

        def kinds = %i[creature]
        def hook = part == :keyword ? :static_abilities : nil
        def class_base_name = "KickedKeyword"

        def body_source
          return unless part == :counters

          "def entering_counters = kicker_cost.paid? ? #{counters.inspect} : {}\n"
        end

        def class_source(name)
          <<~RUBY
            class #{name} < Abilities::Static::KeywordGrant
              keyword_grants Keywords::#{keyword.upcase}

              applicable_targets { [source] }

              conditions { source.kicked? }
            end
          RUBY
        end
      end
    end
  end
end
