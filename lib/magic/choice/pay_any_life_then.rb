module Magic
  class Choice
    # "You may pay any amount of life. If you do, ...": answer with `game.resolve_choice!(amount: n)` (clamped to
    # 0..life; default all of it). Declining pays nothing. Follow-up effects live in a generated subclass's `resolve!`
    # (after `super`) and read `life_paid`; they are guarded on it being positive ("If you do").
    class PayAnyLifeThen < Magic::Choice::May
      def payment_choice? = true

      attr_reader :life_paid

      def initialize(actor:, **)
        @life_paid = 0
        super(actor: actor)
      end

      def max = chooser.life

      def resolve!(amount: max)
        @life_paid = amount.clamp(0, max)
        chooser.lose_life(@life_paid) if @life_paid.positive?
      end

      def decline! = resolve!(amount: 0)
    end
  end
end
