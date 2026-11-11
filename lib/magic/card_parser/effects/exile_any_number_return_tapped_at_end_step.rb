# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Exile any number of target creatures. At the beginning of the next end step, return those cards to the
      # battlefield tapped under their owners' control." (Morningtide's Light). Targets are chosen on resolution
      # (`choice_amount = 0..choices.size`, see TapUpToTargets). Tokens cease to exist in exile, so only the cards
      # still in exile come back; `DelayedReturn` checks that.
      class ExileAnyNumberReturnTappedAtEndStep < Data.define(:reference)
        include Effect

        LINE = /\AExile any number of target (?<kind>creatures|artifacts|enchantments|permanents)(?: (?<controller>you control|an opponent controls))?\. At the beginning of the next end step, return those cards to the battlefield tapped under their owners' control\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          reference = PermanentTarget::PATTERN.match("target #{m[:kind].downcase.delete_suffix('s')} #{m[:controller]}".strip)
          new(reference:) if reference
        end

        def max_targets = "choices.size"
        def target_choices = PermanentTarget.choices(reference)
        def optional_target? = true

        def resolve_call
          "cards = targets.map(&:card)\ntargets.each { exile_target _1 }\ngame.subscribe(DelayedReturn.new(game: game, cards: cards, enters_tapped: true))"
        end
      end
    end
  end
end
