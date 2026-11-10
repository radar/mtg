module Magic
  class Choice
    # "Discard a card at random unless you pay {E}{E}.": accepting pays the energy; declining discards a random card
    # from the chooser's hand. The resolving spell is still in the hand zone while it is on the stack, so the actor is
    # never a candidate. Callers discard directly (`discard_at_random`) when the energy can't be paid.
    class PayEnergyOrDiscardAtRandom < Magic::Choice::PayEnergy
      def self.discard_at_random(player, except:)
        player.hand.cards.to_a.reject { _1 == except }.sample&.discard!
      end

      def decline!
        self.class.discard_at_random(chooser, except: actor)
      end
    end
  end
end
