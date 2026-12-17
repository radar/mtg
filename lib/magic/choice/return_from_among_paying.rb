module Magic
  class Choice
    # "Mill three cards. Then you may pay {1} and 3 life. If you do, put a card from among those cards into your
    # hand." Choosing a card pays `mana` and `life` first (automatically, or `payment:` as for `Costs::Mana#pay!`);
    # choosing nothing pays nothing.
    class ReturnFromAmongPaying < ReturnFromAmong
      def payment_choice? = true

      attr_reader :mana, :life

      def initialize(actor:, cards:, filter:, mana: {}, life: 0, count: 1)
        @mana = mana
        @life = life
        super(actor: actor, cards: cards, filter: filter, count: count)
      end

      def can_pay?
        chooser.life >= life && (mana.empty? || Costs::Mana.new(mana).can_pay?(chooser))
      end

      def resolve!(target: nil, targets: nil, payment: nil)
        chosen = targets ? targets.to_a : [target].compact
        return if chosen.empty?

        raise ArgumentError, "cannot pay the cost" unless can_pay?

        pay!(payment)
        super(targets: chosen)
      end

      private

      def pay!(payment)
        unless mana.empty?
          cost = Costs::Mana.new(mana)
          if payment
            cost.pay!(player: chooser, payment: payment)
          else
            cost.auto_pay(player: chooser)
            cost.finalize!(chooser)
          end
        end
        chooser.lose_life(life) if life.positive?
      end
    end
  end
end
