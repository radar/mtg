module Magic
  module Cards
    RooftopPercher = Creature("Rooftop Percher") do
      type T::Creature, T::Creatures["Shapeshifter"]
      cost generic: 5
      power 3
      toughness 3
      keywords :flying, :changeling
    end

    class RooftopPercher < Creature
      class ExileChoice < Magic::Choice::Targeted
        def choice_amount = 0..2
        def decline! = gain_life(3)

        def choices
          game.graveyard_cards
        end

        def resolve!(targets:)
          raise ArgumentError, "at most two cards may be chosen" if targets.size > 2

          targets.each { |target| exile_target(target) }
          gain_life(3)
        end
      end

      class ETB < TriggeredAbility::EnterTheBattlefield
        def target_choice = RooftopPercher::ExileChoice.new(actor: actor)
      end

      def etb_triggers = [ETB]
    end
  end
end
