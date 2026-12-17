module Magic
  module Zones
    class Battlefield < Zone
      extend Forwardable

      def_delegators :items, :creatures, :planeswalkers, :artifacts, :not_controlled_by, :controlled_by, :owned_by, :nonland, :nontoken

      # Direct zone bookkeeping and cleanup still need the phased-out objects.
      def including_phased_out = @items
      def phased_out = @items.phased_out

      def items
        return @items unless @items.any?(&:phased_out?)

        CardList.new(@items.reject(&:phased_out?))
      end

      def battlefield?
        true
      end

      def add(permanent, _index = 0)
        raise "Attempting to add a card to battlefield -- should be a permanent" if permanent.is_a?(Magic::Card)
        @items << permanent
      end

      def static_abilities
        StaticAbilities.new(permanents.flat_map(&:static_abilities))
      end

      def permanents
        items
      end

      # Every permanent, not only creatures: an artifact that became a creature until
      # end of turn, or a once-each-turn ability of a land, resets here too.
      def cleanup
        @items.each(&:cleanup!)
      end
    end
  end
end
