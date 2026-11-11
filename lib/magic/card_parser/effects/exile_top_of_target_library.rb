# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Exile the top two cards of target opponent's library." (Maralen, Fae Ascendant). The cards are exiled face up
      # with nothing more done to them; fewer are exiled if the library is shorter.
      class ExileTopOfTargetLibrary < Data.define(:amount, :who)
        include Effect

        LINE = /\AExile the top (?<amount>\w+) cards? of (?<who>target opponent|target player)'s library\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(amount: m[:amount].casecmp?("card") ? 1 : Number.parse(m[:amount]), who: m[:who].downcase)
        end

        def target_choices = who == "target player" ? "game.players" : "game.opponents(controller)"
        def resolve_call = "target.library.first(#{amount}).each { exile_target(_1) }"
      end
    end
  end
end
