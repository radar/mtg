# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "exile it. If you do, you gain 4 life." (Mazemind Tome, where "it" is ~): ~ is exiled only if it is still on
      # the battlefield (a permanent's `zone` is nil once it has left), and the plain effects after "If you do" run
      # only then.
      class ExileThisIfYouDo < Data.define(:effects)
        include Effect

        LINE = /\A[Ee]xile (?:it|~)\. If you do, (?<rest>.+?)\.?\z/

        def self.parse(text)
          return unless (m = LINE.match(text))

          list = EffectList.parse(m[:rest]) or return
          return unless list.effects.all? { ConditionalEffect.plain?(_1) }

          new(effects: list.effects)
        end

        def definitions = effects.filter_map(&:definitions).uniq.join("\n").then { _1.empty? ? nil : _1 }

        def resolve_call
          body = effects.map(&:resolve_call).join("\n").lines.map { "  #{_1.chomp}\n" }.join
          "if #{THIS}.zone\n  exile_target #{THIS}\n#{body}end"
        end
      end
    end
  end
end
