module Magic
  module Cards
    Meteorite = Artifact("Meteorite") do
      cost generic: 5

      enters_the_battlefield_targeting do
        Meteorite::Choice.new(actor: actor)
      end
    end

    class Meteorite < Artifact
      class Choice < Magic::Choice::Targeted
        def choices
          game.any_target
        end

        def choice_amount = 1

        def resolve!(target:)
          actor.deal_damage(2, to: target)
        end
      end

      class ManaAbility < TapManaAbility
        choices :all
      end

      def activated_abilities = [ManaAbility]
    end
  end
end
