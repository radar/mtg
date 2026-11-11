module Magic
  module Costs
    # "As an additional cost to cast this spell, you may choose a creature type and behold two creatures of that
    # type." (Celestial Reunion.) Optional, so it uses the kicker plumbing like `Costs::OptionalBehold`:
    # `Cast#pay_kicker(type: "Elf", cards: [a, b])` names the chosen creature type and the `count` creatures
    # (permanents you control or cards in your hand) beholden. The spell's "the chosen type" effects read
    # `kicker_cost.chosen_type`; `Actions::Cast` calls `reset!` once the spell has resolved or been countered.
    class OptionalBeholdChosenType
      attr_reader :source, :count, :chosen_type

      def initialize(source, count:)
        @source = source
        @count = count
        @paid = false
        @chosen_type = nil
      end

      # The permanents you control and the cards in your hand that can be beheld.
      def candidates(player, type)
        permanents = player.permanents.select { _1.creature? && _1.type?(type) }
        cards = player.hand.cards.select { _1.creature? && _1.type?(type) && !_1.equal?(source) }
        [*permanents, *cards]
      end

      def can_pay?(player) = Types::Creatures.values.any? { candidates(player, _1).size >= count }

      def pay(player:, payment:)
        type = payment.fetch(:type)
        cards = payment.fetch(:cards)
        raise "must behold #{count} creatures of the chosen type" unless cards.size == count && cards.uniq.size == count
        raise "#{cards.map(&:name).join(', ')} can't be beheld as #{type} for #{source.name}" unless (cards - candidates(player, type)).empty?

        cards.each { _1.reveal! if _1.is_a?(Magic::Card) }
        @chosen_type = type
        @paid = true
      end

      def paid? = @paid

      def reset!
        @paid = false
        @chosen_type = nil
      end
    end
  end
end
