module Magic
  module Cards
    class RiseOfTheWitchKing < Sorcery
      card_name "Rise of the Witch-king"
      cost "{2}{B}{G}"

      # "...you may return another permanent card from your graveyard to the battlefield." Not targeted. `except` is the
      # card sacrificed this way, which "another" excludes.
      class ReturnChoice < Magic::Choice::May
        def initialize(actor:, except:)
          @except = except
          super(actor: actor)
        end

        def prompt = "Return another permanent card from your graveyard to the battlefield?"

        def choices = chooser.graveyard.cards.select { _1.permanent? && _1 != @except }

        def resolve!(card:)
          raise ArgumentError, "can't return #{card&.name.inspect}" unless choices.include?(card)

          reanimate card, controller: chooser
        end
      end

      class SacrificeChoice < Magic::Choice::SacrificeCreatures
        def after_sacrifices
          sacrificed = selected[controller]&.first
          return unless sacrificed

          choice = ReturnChoice.new(actor: actor, except: sacrificed.card)
          game.add_choice(choice) if choice.choices.any?
        end
      end

      def resolve!
        SacrificeChoice.each_player(actor: self)
      end
    end
  end
end
