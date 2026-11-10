module Magic
  module Cards
    AGalvanicDischarge = Instant("A-Galvanic Discharge") do
      cost red: 1
    end

    class AGalvanicDischarge < Instant
      class PayAnyEnergyChoice < Magic::Choice::PayAnyEnergyThen
        def resolve!(**args)
          super(**args)
          deal_damage(energy_paid, to: target) if energy_paid.positive?
        end
      end

      def target_choices
        (battlefield.creatures + battlefield.planeswalkers)
      end

      def resolve!(target:)
        nil
        gain_energy 2
        game.choices.add(PayAnyEnergyChoice.new(actor: self, target: target))
      end
    end
  end
end
