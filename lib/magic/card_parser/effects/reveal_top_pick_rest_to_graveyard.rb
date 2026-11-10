# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Reveal the top four cards of your library. You may put a permanent card from among them into your hand. Put
      # the rest into your graveyard." (Malevolent Rumble). The pick is a player choice (Choice::RevealTopThenPick);
      # the effects after it run when it resolves, including when the player takes no card.
      class RevealTopPickRestToGraveyard < Data.define(:amount, :card_type)
        include Effect

        BODY = /Reveal the top (?<amount>\d+|\w+) cards? of your library\. You may put an? (?<type>permanent|[a-z-]+) card from among them into your hand\. Put the rest into your graveyard\./i
        LINE = /\A#{BODY}?\z/i
        # The three sentences when more effects follow in the same text; EffectList.parse parses them separately.
        PREFIX = /\A#{BODY}(?= )/i

        def self.parse(text)
          new(amount: Number.parse($~[:amount]), card_type: $~[:type].downcase) if LINE.match(text)
        end

        def may_choice? = true
        def choice_base = "Magic::Choice::RevealTopThenPick"
        def choice_class_name = "RevealPickChoice"

        def choice_args
          check = card_type == "permanent" ? "card.permanent?" : "card.type?(#{card_type.capitalize.inspect})"
          ["amount: #{amount}", "filter: ->(card) { #{check} }"]
        end
      end
    end
  end
end
