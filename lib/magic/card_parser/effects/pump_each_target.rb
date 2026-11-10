# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "One or two target creatures each get +2/+1 until end of turn." (Appeal to Eirdu) / "Up to two target
      # creatures each get +1/+1 until end of turn." Several targets chosen on resolution (see
      # TapUpToTargets): `choice_amount = 0..N`, `resolve!(targets:)`.
      class PumpEachTarget < Data.define(:max_targets, :reference, :power, :toughness)
        include Effect

        LINE = %r{\A(?:One or (?<one_or>\w+)|Up to (?<up_to>\w+)) target (?<kind>creatures)(?: (?<controller>you control|an opponent controls))? each get (?<power>[+-]\d+)/(?<toughness>[+-]\d+) until end of turn\.?\z}i

        def self.parse(text)
          return unless (m = LINE.match(text))

          count = Number.parse(m[:one_or] || m[:up_to])
          return unless count > 1

          reference = PermanentTarget::PATTERN.match("target creature #{m[:controller]}".strip)
          new(max_targets: count, reference:, power: m[:power].to_i, toughness: m[:toughness].to_i)
        end

        def target_choices = PermanentTarget.choices(reference)
        def optional_target? = true
        def resolve_call = "targets.each { pump _1, #{power}, #{toughness} }"
      end
    end
  end
end
