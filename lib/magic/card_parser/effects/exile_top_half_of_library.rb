# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Target opponent exiles the top half of their library, rounded up." (Ulamog, the Defiler). Half is taken of the
      # library size as the effect resolves; an odd library rounds up.
      class ExileTopHalfOfLibrary < Data.define(:who)
        include Effect

        LINE = /\A(?<who>target opponent|target player) exiles the top half of their library, rounded up\.?\z/i

        def self.parse(text)
          new(who: $~[:who].downcase) if LINE.match(text)
        end

        def target_choices = who == "target player" ? "game.players" : "game.opponents(controller)"

        def resolve_call = "target.library.first((target.library.count + 1) / 2).each(&:exile!)"
      end
    end
  end
end
