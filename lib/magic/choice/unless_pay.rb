module Magic
  class Choice
    # "Sacrifice ~ unless you pay {W}{W}." / "Tap ~ unless you pay 2 life." / "... unless you
    # discard a card." / "... unless you sacrifice a creature." Answer with `payment:` (mana as in
    # `Costs::Mana#pay`, else the mana is paid automatically; or the card/permanent to discard or
    # sacrifice); declining, or being unable to pay, applies the penalty to the actor.
    class UnlessPay < Magic::Choice::May
      PENALTIES = %i[sacrifice tap].freeze

      attr_reader :penalty, :mana, :life, :discard, :sacrifice_type

      def initialize(actor:, penalty:, mana: nil, life: nil, discard: false, sacrifice_type: nil)
        raise ArgumentError, "unknown penalty #{penalty.inspect}" unless PENALTIES.include?(penalty)

        @penalty = penalty
        @mana = mana
        @life = life
        @discard = discard
        @sacrifice_type = sacrifice_type
        super(actor: actor)
      end

      # What can be discarded or sacrificed to avoid the penalty.
      def choices
        return hand.cards.to_a if discard
        return chooser.permanents.select { _1.type?(sacrifice_type) } if sacrifice_type

        []
      end

      # Accept, then the mana (paid automatically for `:auto`) or the card/permanent to give up; paying life
      # needs nothing more (`Choice::Asking`).
      def questions(answers = {})
        accept = [ACCEPT, accept_question]
        return [accept] if answers[ACCEPT] == false

        payment = if mana then Questions::ManaPayment.new(id: :payment, prompt:, cost: mana)
                  elsif discard || sacrifice_type then Questions::PickOne.new(id: :payment, prompt:, options: choices)
                  end
        payment ? [accept, [:payment, payment]] : [accept]
      end

      def auto_pays_without_payment? = true

      def resolve!(payment: nil)
        paid = if mana then pay_mana(payment)
               elsif life then pay_life
               elsif discard || sacrifice_type then pay_card(payment)
               end
        unpaid! unless paid
      end

      def decline! = unpaid!

      private

      def pay_mana(payment)
        cost = Costs::Mana.new(mana)
        return false unless cost.can_pay?(chooser)

        if payment
          cost.pay!(player: chooser, payment: payment)
        else
          cost.auto_pay(player: chooser)
          cost.finalize!(chooser)
        end
        true
      end

      # A player can't pay more life than they have.
      def pay_life
        return false if chooser.life < life

        lose_life chooser, life
        true
      end

      def pay_card(card)
        return false unless choices.include?(card)

        discard ? card.move_to_graveyard! : card.sacrifice!
        true
      end

      def unpaid!
        penalty == :sacrifice ? sacrifice(actor) : actor.tap!
      end
    end
  end
end
