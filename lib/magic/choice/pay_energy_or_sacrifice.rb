module Magic
  class Choice
    # "Sacrifice that creature unless you pay an amount of {E} equal to its mana value." (Volatile Stormdrake): the actor
    # is the creature, so its (new) controller is the chooser. Accepting pays the energy; declining sacrifices it.
    # Callers sacrifice directly when the energy can't be paid.
    class PayEnergyOrSacrifice < Magic::Choice::PayEnergy
      def initialize(actor:)
        super(actor: actor, amount: actor.mana_value)
      end

      def decline!
        actor.sacrifice!
      end
    end
  end
end
