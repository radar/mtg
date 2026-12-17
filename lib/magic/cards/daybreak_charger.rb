module Magic
  module Cards
    DaybreakCharger = Creature("Daybreak Charger") do
      cost generic: 1, white: 1
      creature_type("Unicorn")
      power 3
      toughness 1

      enters_the_battlefield_targeting do
        DaybreakCharger::Choice.new(actor: actor)
      end
    end

    class DaybreakCharger < Creature
      class Choice < Magic::Choice::Targeted
        def choices = battlefield.creatures
        def choice_amount = 1

        def resolve!(target:)
          pump target, 2
        end
      end
    end
  end
end
