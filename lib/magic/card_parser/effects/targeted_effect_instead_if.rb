# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "target creature an opponent controls gets -1/-1 until end of turn. If a creature died this turn, that creature
      # gets -13/-13 until end of turn instead." (Tragic Banshee): a targeted effect that a stronger one on the same
      # target replaces when a `Condition` holds as it resolves. `ConditionalEffect` only folds plain effects.
      class TargetedEffectInsteadIf < Data.define(:effect, :condition, :replacement)
        include Effect

        LINE = /\A(?<first>[^.]+)\. If (?<condition>[^,]+), (?<second>(?:that creature|it) [^.]+?),? instead\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          effect = Effect.parse(m[:first]) or return
          return unless effect.target_choices && !effect.earlier_target? && !effect.optional_target? && effect.choice_base.nil?

          second = m[:second].sub(/\Ait /i, "that creature ")
          replacement = Effect.parse(second[0].upcase + second[1..]) or return
          return unless replacement.earlier_target? && replacement.choice_base.nil?

          condition = Condition.parse(m[:condition]) or return
          new(effect:, condition: condition.gsub(/\bsource\b/, THIS), replacement:)
        end

        def target_choices = effect.target_choices

        def definitions = [effect.definitions, replacement.definitions].compact.uniq.join("\n").then { _1.empty? ? nil : _1 }

        def resolve_call
          indent = ->(call) { call.lines.map { "  #{_1.chomp}\n" }.join }
          "if #{condition}\n#{indent.(replacement.resolve_call)}else\n#{indent.(effect.resolve_call)}end"
        end
      end
    end
  end
end
