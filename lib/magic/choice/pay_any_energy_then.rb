module Magic
  class Choice
    # A PayAnyEnergy whose follow-up effects live in a generated subclass's `resolve!` (after `super`). They read
    # `energy_paid` ("that much damage", "for each {E} paid this way") and `target`, the spell's earlier target
    # ("Choose target creature or planeswalker."). Declining pays 0 and still runs them.
    class PayAnyEnergyThen < Magic::Choice::PayAnyEnergy
      attr_reader :target, :energy_paid

      def initialize(actor:, target: nil)
        @target = target
        @energy_paid = 0
        super(actor: actor)
      end

      def resolve!(amount: max)
        @energy_paid = amount.clamp(0, max)
        super(amount: @energy_paid)
      end

      def decline! = resolve!(amount: 0)
    end
  end
end
