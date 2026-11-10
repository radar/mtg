# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "You may put the exiled card onto the battlefield if it's a creature card. If you don't put it onto the
      # battlefield, put it into its owner's hand." (The Creation of Avacyn, chapter III). A creature card gets a
      # `Choice::May` (accept = battlefield, decline = owner's hand); any other card goes straight to its owner's hand.
      class MayPutExiledCreatureOntoBattlefieldOrHand < Data.define
        include Effect

        LINE = /\AYou may put the exiled card onto the battlefield if it's a creature card\. If you don't put it onto the battlefield, put it into its owner's hand\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def definitions
          <<~RUBY
            class PutExiledCardOntoBattlefield < Magic::Choice::May
              def initialize(actor:, card:)
                super(actor: actor)
                @card = card
              end

              def resolve!
                @card.resolve!
              end

              def decline!
                @card.move_to_hand!(@card.owner)
              end
            end
          RUBY
        end

        def resolve_call
          <<~RUBY.chomp
            (card = #{THIS}.state[:face_down_exiled_card]
             if card&.creature?
               game.add_choice(PutExiledCardOntoBattlefield.new(actor: #{THIS}, card: card))
             elsif card
               card.move_to_hand!(card.owner)
             end)
          RUBY
        end
      end
    end
  end
end
