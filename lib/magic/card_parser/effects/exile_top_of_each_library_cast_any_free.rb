# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "exile the top card of each player's library, then you may cast any number of spells from among those cards
      # without paying their mana costs." (Etali, Primal Storm). A `FreeCastAnyChoice` offers the nonland exiled cards
      # one at a time (`game.resolve_choice!(target: card)` casts it via `Choice::FreeCast`, then asks again for the
      # rest; `game.skip_choice!` stops). Cards not cast stay in exile.
      class ExileTopOfEachLibraryCastAnyFree < Data.define
        include Effect

        LINE = /\AExile the top card of each player's library, then you may cast any number of spells from among those cards without paying their mana costs\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def definitions
          <<~RUBY
            class FreeCastAnyChoice < Magic::Choice::Targeted
              def initialize(actor:, exiled:)
                @exiled = exiled
                super(actor: actor)
              end

              def targets? = false

              def prompt = "You may cast any number of spells from among the exiled cards without paying their mana costs."

              def choices = @exiled.reject(&:land?).select { _1.zone&.exile? }

              def choice_amount = 0..1

              def resolve!(target:)
                raise ArgumentError, "\#{target&.name.inspect} isn't one of the exiled cards" unless choices.include?(target)

                rest = @exiled - [target]
                Magic::Choice::FreeCast.start(actor: actor, card: target, exile_after: false)
                choice = self.class.new(actor: actor, exiled: rest)
                game.choices.add(choice) if choice.choices.any?
              end
            end
          RUBY
        end

        def resolve_call
          <<~RUBY.chomp
            exiled = game.players.filter_map { _1.library.cards.first }
            exiled.each { exile_target(_1) }
            choice = FreeCastAnyChoice.new(actor: #{THIS}, exiled:)
            game.choices.add(choice) if choice.choices.any?
          RUBY
        end
      end
    end
  end
end
