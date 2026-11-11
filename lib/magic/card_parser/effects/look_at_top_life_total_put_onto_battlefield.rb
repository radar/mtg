# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Look at the top X cards of your library, where X is your life total. You may put any number of nonland
      # permanent cards with mana value 3 or less from among them onto the battlefield. Then shuffle." (Ajani, Outland
      # Chaperone.) The pick is a Choice::PutOntoBattlefieldFromAmong that shuffles instead of binning the rest.
      class LookAtTopLifeTotalPutOntoBattlefield < Data.define(:max_mana_value)
        include Effect

        LINE = /\ALook at the top X cards of your library, where X is your life total\. You may put any number of nonland permanent cards with mana value (?<mv>\d+) or less from among them onto the battlefield\. Then shuffle\.?\z/i

        def self.parse(text)
          new(max_mana_value: $~[:mv].to_i) if LINE.match(text)
        end

        def choice_base = "Magic::Choice::PutOntoBattlefieldFromAmong"
        def choice_class_name = "PutChoice"

        def choice_args
          ["cards: controller.library.cards.first([controller.life, 0].max)",
           "filter: ->(card) { card.permanent? && !card.land? && card.mana_value <= #{max_mana_value} }",
           "shuffle: true"]
        end
      end
    end
  end
end
