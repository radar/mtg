# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Tap up to two target creatures an opponent controls." Several targets chosen on resolution
      # (see CountersOnUpToTargets): `choice_amount = 0..N`, `resolve!(targets:)`.
      class TapUpToTargets < Data.define(:max_targets, :reference)
        include Effect

        LINE = /\ATap up to (?<count>\w+) target (?<kind>creatures|artifacts|lands|permanents)(?: (?<controller>you control|an opponent controls))?\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          count = Number.parse(m[:count])
          return unless count > 1

          reference = PermanentTarget::PATTERN.match("target #{m[:kind].downcase.delete_suffix('s')} #{m[:controller]}".strip)
          new(max_targets: count, reference:)
        end

        def target_choices = PermanentTarget.choices(reference)
        def optional_target? = true
        def resolve_call = "targets.each { tap_permanent _1 }"
      end
    end
  end
end
