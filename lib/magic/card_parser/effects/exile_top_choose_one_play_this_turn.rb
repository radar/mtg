# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Exile the top two cards of your library, then choose one of them. You may play that card this turn."
      # (Party Thrasher.) `EffectList` rewrites the two sentences into "exile the top two cards of your library,
      # choose one of them, playable this turn". The player picks one of the exiled cards (Choice::PlayOneOfExiled);
      # only that card can be played this turn.
      class ExileTopChooseOnePlayThisTurn < Data.define(:amount)
        include Effect

        LINE = /\AExile the top (?<amount>\w+) cards of your library, choose one of them, playable this turn\.?\z/i

        def self.parse(text)
          new(amount: Number.parse($~[:amount])) if LINE.match(text)
        end

        def choice_base = "Magic::Choice::PlayOneOfExiled"
        def choice_class_name = "ChooseExiledChoice"
        def choice_guard = "controller.library.first"

        def choice_args
          ["cards: controller.library.first(#{amount}).to_a.each { exile_target _1 }"]
        end
      end
    end
  end
end
