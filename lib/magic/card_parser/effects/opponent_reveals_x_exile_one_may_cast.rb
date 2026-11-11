# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Target opponent reveals X cards from their hand, where X is the number of Goblins you control. You choose one
      # of those cards. That player exiles it. If an instant or sorcery card is exiled this way, you may cast it for as
      # long as you control ~, and mana of any type can be spent to cast that spell." (Taster of Wares.) The four
      # sentences are one effect (`SPAN` keeps them together in EffectList). The opponent picks the revealed cards
      # (`Choice::OpponentRevealsFromHand`), then you pick one to exile (`Choice::ExileOneOfRevealed`), which grants
      # the cast permission via `PlayPermissions#grant_while_controlling`.
      class OpponentRevealsXExileOneMayCast < Data.define(:count)
        include Effect

        # EffectList's "where X is ..." rewrite strips that clause and binds X before this is parsed, so it is optional.
        SPAN = /Target opponent reveals X cards from their hand(?:, where X is the number of (?<what>[\w ]+?) you control)?\. You choose one of those cards\. That player exiles it\. If an instant or sorcery card is exiled this way, you may cast it for as long as you control ~, and mana of any type can be spent to cast that spell\./i
        LINE = /\A#{SPAN}\z/

        def self.parse(text)
          return unless (m = LINE.match(text))

          count = m[:what] ? Count.parse("#{m[:what]} you control", this: Effect::THIS) : (Number.parse("X") if Number.x_bound?)
          new(count:) if count
        end

        def target_choices = "game.opponents(controller)"

        def resolve_call
          <<~RUBY.chomp
            choice = Magic::Choice::OpponentRevealsFromHand.new(actor: #{Effect::THIS}, player: target, amount: #{count})
            game.add_choice(choice) if choice.amount.positive?
          RUBY
        end
      end
    end
  end
end
