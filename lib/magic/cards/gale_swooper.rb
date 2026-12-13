module Magic
  module Cards
    GaleSwooper = Creature("Gale Swooper") do
      cost generic: 3, white: 1
      creature_type("Griffin")
      power 3
      toughness 2
    end

    class GaleSwooper < Creature
      class Choice < Magic::Choice
        def choices = creatures_you_control

        def resolve!(target:)
          target.grant_flying!
        end
      end

      class ETB < TriggeredAbility::EnterTheBattlefield
        def call
          game.choices.add(Choice.new(actor: actor))
        end
      end

      def etb_triggers = [ETB]
    end
  end
end
