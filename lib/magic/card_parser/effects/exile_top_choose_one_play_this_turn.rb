# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Exile the top two cards of your library, then choose one of them. You may play that card this turn."
      # (Party Thrasher.) `EffectList` rewrites the two sentences into "exile the top two cards of your library,
      # choose one of them, playable this turn". The player picks one of the exiled cards (Choice::PlayOneOfExiled);
      # only that card can be played this turn.
      #
      # "Exile the top two cards of your library. Choose one of them. Until the end of your next turn, you may play that
      # card." (Strongbox Raider) is rewritten to "..., playable until the end of your next turn".
      class ExileTopChooseOnePlayThisTurn < Data.define(:amount, :until_next_turn)
        include Effect

        LINE = /\AExile the top (?<amount>\w+) cards of your library, choose one of them, playable (?:(?<this>this turn)|until the end of your next turn)\.?\z/i

        def self.parse(text)
          new(amount: Number.parse($~[:amount]), until_next_turn: $~[:this].nil?) if LINE.match(text)
        end

        def choice_base = "Magic::Choice::PlayOneOfExiled"
        def choice_class_name = "ChooseExiledChoice"
        def choice_guard = "controller.library.first"

        def choice_args
          ["cards: controller.library.first(#{amount}).to_a.each { exile_target _1 }", *("until_next_turn: true" if until_next_turn)]
        end
      end
    end
  end
end
