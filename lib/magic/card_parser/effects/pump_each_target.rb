# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "One or two target creatures each get +2/+1 until end of turn." (Appeal to Eirdu) / "Up to two target
      # creatures each get +1/+1 until end of turn." Several targets chosen on resolution (see
      # TapUpToTargets): `choice_amount = 0..N`, `resolve!(targets:)`. "Up to X target creatures you control
      # get +X/+X until end of turn, where X is ..." (Prismabasher) binds X through `Number.with_x`, so the
      # count and amounts are Ruby expressions.
      class PumpEachTarget < Data.define(:max_targets, :reference, :power, :toughness)
        include Effect

        LINE = %r{\A(?:One or (?<one_or>\w+)|Up to (?<up_to>\w+)) target (?<kind>creatures)(?: (?<controller>you control|an opponent controls))? (?:each )?gets? (?<power>[+-](?:\d+|X))/(?<toughness>[+-](?:\d+|X)) until end of turn\.?\z}i

        def self.parse(text)
          return unless (m = LINE.match(text))

          word = m[:one_or] || m[:up_to]
          return if word == "X" && !Number.x_bound?
          return if [m[:power], m[:toughness]].any? { _1.end_with?("X") } && !Number.x_bound?

          count = Number.parse(word)
          return if count.is_a?(Integer) && count <= 1

          reference = PermanentTarget::PATTERN.match("target creature #{m[:controller]}".strip)
          new(max_targets: count, reference:, power: amount(m[:power]), toughness: amount(m[:toughness]))
        end

        def self.amount(text)
          return text.to_i unless text.end_with?("X")

          text.start_with?("-") ? "-(#{Number.parse('X')})" : Number.parse("X")
        end

        def target_choices = PermanentTarget.choices(reference)
        def optional_target? = true
        def definitions = (max_targets.is_a?(Integer) ? nil : "def max_targets = #{max_targets}\n")
        def resolve_call = "targets.each { pump _1, #{power}, #{toughness} }"
      end
    end
  end
end
