module Magic
  module Events
    # A permanent has explored (rule 701.44b: after the whole process, even if parts of it were impossible).
    # `card` is the revealed card, nil when the library was empty ("explores a land card" / "a nonland card").
    class PermanentExplored
      attr_reader :permanent, :card

      def initialize(permanent:, card: nil)
        @permanent = permanent
        @card = card
      end

      def land? = !!card&.land?
      def nonland? = !card.nil? && !card.land?
    end
  end
end
