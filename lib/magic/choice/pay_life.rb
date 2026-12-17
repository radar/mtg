module Magic
  class Choice
    # "You may pay 1 life. If you do, ...": accepting (`game.resolve_choice!`) pays the life; declining
    # (`game.skip_choice!`) does nothing. The effects that follow "If you do" are run by a subclass after `super`, so
    # they never run when the choice is declined. Callers add it only when `can_pay?`. Like Choice::PayEnergy.
    class PayLife < Magic::Choice::May
      def payment_choice? = true

      attr_reader :amount

      def initialize(actor:, amount: 1)
        @amount = amount
        super(actor: actor)
      end

      # A player can't pay more life than they have.
      def can_pay? = chooser.life >= amount

      def resolve!
        chooser.lose_life(amount)
      end
    end
  end
end
