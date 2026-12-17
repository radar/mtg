module Magic
  module Cards
    WitchsClinic = Card("Witch's Clinic") { type "Land" }

    class WitchsClinic < Card
      class ManaAbility < Magic::TapManaAbility
        choices :colorless
      end

      # "{2}, {T}: Target commander gains lifelink until end of turn."
      class LifelinkAbility < Magic::ActivatedAbility
        costs "{2}, {T}"

        def target_choices
          game.battlefield.creatures.select(&:commander?)
        end

        def resolve!(target:)
          give_keyword(target, :lifelink)
        end
      end

      def activated_abilities = [ManaAbility, LifelinkAbility]
    end
  end
end
