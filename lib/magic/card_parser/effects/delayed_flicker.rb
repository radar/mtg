# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Exile another target creature you control. Return that card to the battlefield under its owner's control at the
      # beginning of the next end step." (Kykar, Zephyr Awakener) and "Exile another target creature you own. Return it
      # to the battlefield under your control at the beginning of the next end step." (Charming Prince). The card comes
      # back through `DelayedReturn` (under its owner's control, which for "you own" is you); a token stays gone.
      class DelayedFlicker < Data.define(:reference)
        include Effect

        LINE = /\AExile (?<target>#{PermanentTarget::PATTERN})\. Return (?:that card|it) to the battlefield under (?:its owner's|your) control at the beginning of the next end step\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))
          # "under your control" is only the owner's control when you own it.
          return if text.match?(/under your control/i) && m[:controller]&.downcase != "you own"

          new(reference: m)
        end

        def target_choices = PermanentTarget.choices(reference)
        def optional_target? = PermanentTarget.optional?(reference)

        def resolve_call
          "card = target.card\nexile_target target\ngame.subscribe(DelayedReturn.new(game: game, cards: [card]))"
        end
      end
    end
  end
end
