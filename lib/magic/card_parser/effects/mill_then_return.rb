# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Mill four cards, then you may return a permanent card from among them to your hand."
      # The return is a player choice (Choice::ReturnFromAmong) over the milled cards, so the
      # effects after it run when that choice resolves.
      # "Mill three cards, then you may pay {1} and 3 life to return a card from among them to your hand." (Ripples of
      # Undeath, rewritten from two sentences by EffectList) uses Choice::ReturnFromAmongPaying: choosing a card pays.
      class MillThenReturn < Data.define(:amount, :card_type, :mana, :life)
        include Effect

        LINE = /\AMill (?<amount>\d+|\w+) cards?(?:, then you may (?:pay (?<pay>[^,]+?) to return|return)|\. You may put) an? (?:(?<type>permanent|[a-z-]+) card|(?<x>card with \{X\} in its mana cost)|(?<any>card)) from among them (?:to|into) your hand\.?\z/i
        X_COST = "x_cost"
        ANY = "any"

        def initialize(amount:, card_type:, mana: {}, life: 0) = super

        def self.parse(text)
          return unless LINE.match(text)

          m = $~
          mana, life = parse_payment(m[:pay])
          type = if m[:x] then X_COST elsif m[:any] then ANY else m[:type].downcase end
          new(amount: Number.parse(m[:amount]), card_type: type, mana: mana, life: life)
        end

        def self.parse_payment(text)
          return [{}, 0] unless text

          symbols = text[/(?:\{[^}]+\})+/]
          life = text[/(\d+) life/, 1].to_i
          [symbols ? ManaCost.parse(symbols).to_h : {}, life]
        end

        def paying? = !mana.empty? || life.positive?

        def choice_base = paying? ? "Magic::Choice::ReturnFromAmongPaying" : "Magic::Choice::ReturnFromAmong"
        def choice_class_name = "ReturnChoice"

        def choice_args
          check = case card_type
                  when "permanent" then "card.permanent?"
                  when X_COST then "card.cost.x.to_i.positive?"
                  when ANY then "true"
                  else "card.type?(#{card_type.capitalize.inspect})"
                  end
          args = ["cards: controller.mill(#{amount})", "filter: ->(card) { #{check} }"]
          args += ["mana: #{mana.inspect}", "life: #{life}"] if paying?
          args
        end
      end
    end
  end
end
