# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Double the number of each kind of counter on up to two target creatures and/or artifacts you control." (Zimone,
      # Paradox Sculptor): every counter type a target has gets as many again. "Up to N" targets (`max_targets`), so an
      # activated ability resolves with `targets:` (none is fine).
      class DoubleEachKindOfCounter < Data.define(:max_targets, :kinds, :controller)
        include Effect

        KINDS = { "creatures and/or artifacts" => %w[creatures artifacts], "creatures" => %w[creatures], "artifacts" => %w[artifacts],
                  "permanents" => %w[permanents] }.freeze
        LINE = %r{\ADouble the number of each kind of counter on up to (?<count>\w+) target (?<kinds>#{KINDS.keys.map { Regexp.escape(_1) }.join('|')})(?: (?<controller>you control))?\.?\z}

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(max_targets: Number.parse(m[:count]), kinds: KINDS.fetch(m[:kinds]), controller: m[:controller])
        end

        def target_choices
          base = PermanentTarget::CONTROLLERS.fetch(controller)
          return "#{base}.#{kinds.first}" if kinds.one?

          "(#{kinds.map { "#{base}.#{_1}" }.join(' + ')}).uniq"
        end

        def optional_target? = true

        def resolve_call
          "targets.uniq.each { |permanent| permanent.counters.map(&:class).tally.each { |type, count| add_counter type, to: permanent, amount: count } }"
        end
      end
    end
  end
end
