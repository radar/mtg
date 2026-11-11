# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Exile cards from the top of your library until you exile a nonland card. You may cast that card without paying
      # its mana cost if the spell's mana value is less than or equal to the amount of life you gained this turn.
      # Otherwise, put it into your hand." (Bre of Clan Stoutarm.) A card cheap enough gets a `Choice::May` (accept =
      # cast for free by effect, decline = hand); a dearer card goes straight to the hand.
      class ExileUntilNonlandCastFreeByLifeGainedOrHand < Data.define
        include Effect

        LINE = /\AExile cards from the top of your library until you exile a nonland card\. You may cast that card without paying its mana cost if the spell's mana value is less than or equal to the amount of life you gained this turn\. Otherwise, put it into your hand\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def definitions
          <<~RUBY
            class CastExiledCardOrTakeIt < Magic::Choice::May
              def initialize(actor:, card:)
                super(actor: actor)
                @card = card
              end

              def resolve!
                controller.cast(card: @card, by_effect: true) { _1.mana_cost = 0 }
              end

              def decline!
                @card.move_to_hand!(controller)
              end
            end
          RUBY
        end

        def resolve_call
          <<~RUBY.chomp
            (found = nil
             while (top = controller.library.first)
               exile_target top
               next if top.land?

               found = top
               break
             end
             if found && found.mana_value <= game.current_turn.life_gained_by_player(controller)
               game.add_choice(CastExiledCardOrTakeIt.new(actor: #{THIS}, card: found))
             elsif found
               found.move_to_hand!(controller)
             end)
          RUBY
        end
      end
    end
  end
end
