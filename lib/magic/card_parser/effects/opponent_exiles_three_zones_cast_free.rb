# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Target opponent exiles the top card of their library, a card at random from their graveyard, and a card at
      # random from their hand. You may cast a spell from among cards exiled this way without paying its mana cost."
      # (Crabomination). The two sentences are one effect (`SPAN` keeps them together in EffectList). Lands can't be
      # cast, so the free-cast choice only offers the nonland exiled cards, and is skipped when there are none.
      class OpponentExilesThreeZonesCastFree < Data.define
        include Effect

        SPAN = /Target opponent exiles the top card of their library, a card at random from their graveyard, and a card at random from their hand\. You may cast a spell from among cards exiled this way without paying its mana cost\./i
        LINE = /\A#{SPAN}\z/

        def self.parse(text)
          new if LINE.match?(text)
        end

        def target_choices = "game.opponents(controller)"

        def definitions
          <<~RUBY
            class FreeCastChoice < Magic::Choice::Targeted
              def initialize(actor:, exiled:)
                @exiled = exiled
                super(actor: actor)
              end

              def targets? = false

              def prompt = "You may cast a spell from among the exiled cards without paying its mana cost."

              def choices = @exiled.reject(&:land?)

              def choice_amount = 0..1

              def resolve!(target:)
                Magic::Choice::FreeCast.start(actor: actor, card: target, exile_after: false)
              end
            end
          RUBY
        end

        def resolve_call
          <<~RUBY.chomp
            exiled = [target.library.cards.first, target.graveyard.cards.to_a.sample, target.hand.cards.to_a.sample].compact
            exiled.each { exile_target(_1) }
            choice = FreeCastChoice.new(actor: #{THIS}, exiled:)
            game.add_choice(choice) if choice.choices.any?
          RUBY
        end
      end
    end
  end
end
