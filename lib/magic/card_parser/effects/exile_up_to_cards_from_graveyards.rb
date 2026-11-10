# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Exile up to X target cards from graveyards." (Kozilek's Command): several targets chosen on casting,
      # `resolve!(targets:)`. A bare X is the spell's `{X}` (see `Number.with_x`), so `max_targets` is then a
      # Ruby expression and the mode defines `max_targets` for `Cast::Mode` to enforce.
      class ExileUpToCardsFromGraveyards < Data.define(:max_targets)
        include Effect

        LINE = /\AExile up to (?<count>\w+) target cards from (?:all )?graveyards\.?\z/i

        def self.parse(text)
          new(max_targets: Number.parse($~[:count])) if LINE.match(text)
        end

        def target_choices = "game.graveyard_cards.to_a"
        def optional_target? = true
        def definitions = (max_targets.is_a?(Integer) ? nil : "def max_targets = #{max_targets}\n")
        def resolve_call = "targets.each { exile_target _1 }"
      end
    end
  end
end
