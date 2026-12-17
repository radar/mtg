module Magic
  module Costs
    # "Sacrifice six Blood tokens" (Shilgengar, Sire of Famine): +payment+ is an Array of exactly +amount+ permanents
    # named +name+ that the controller controls.
    class SacrificeNamedPermanents < Sacrifice
      attr_reader :amount, :name

      def initialize(permanent, amount:, name:)
        super(permanent, nil)
        @amount = amount
        @name = name
      end

      def choices
        permanent.controller.permanents.select { |perm| perm.name == name }
      end

      def can_pay?(_player = nil)
        choices.count >= amount
      end

      def unpayable_reason
        "#{permanent.controller.name} controls fewer than #{amount} #{name} permanents" unless can_pay?
      end

      def pay(payment:)
        payment = Array(payment)
        raise ArgumentError, "Sacrifice exactly #{amount} #{name} permanents" unless payment.size == amount && payment.uniq.size == amount
        raise ArgumentError, "Only #{name} permanents you control can be sacrificed" unless payment.all? { |perm| choices.include?(perm) }

        Permanent.move_together(payment, &:sacrifice!)
      end
    end
  end
end
