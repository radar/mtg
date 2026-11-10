# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Target opponent exiles the top three cards of their library. Until the end of your next turn, you may play
      # those cards. If you cast a spell this way, mana of any type can be spent to cast it." (Bloodsoaked Insight).
      # The three sentences are one effect (`SPAN` keeps them together in EffectList). The caster gets play permission
      # until the end of their next turn on each exiled card, with `any_mana: true`.
      class OpponentExilesTopThreeYouMayPlay < Data.define
        include Effect

        SPAN = /Target opponent exiles the top three cards of their library\. Until the end of your next turn, you may play those cards\. If you cast a spell this way, mana of any type can be spent to cast it\./i
        LINE = /\A#{SPAN}\z/

        def self.parse(text)
          new if LINE.match?(text)
        end

        def target_choices = "game.opponents(controller)"

        def resolve_call
          <<~RUBY.chomp
            target.library.take(3).each do |card|
              exile_target(card)
              game.play_permissions.grant_until_end_of_next_turn(card:, player: controller, any_mana: true)
            end
          RUBY
        end
      end
    end
  end
end
