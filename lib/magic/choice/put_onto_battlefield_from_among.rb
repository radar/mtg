module Magic
  class Choice
    # "Reveal the top X cards of your library. You may put any number of permanent cards with mana value X or
    # less from among them onto the battlefield. Then put all cards revealed this way that weren't put onto the
    # battlefield into your graveyard." (Genesis Wave.) `cards` are the revealed cards (still in the library);
    # the player picks any number of those passing `filter` (`resolve!(targets: [...])`, `[]` for none), the
    # rest go to the graveyard.
    #
    # With `shuffle: true` (Ajani, Outland Chaperone: "Look at the top X cards... Then shuffle.") the cards not put
    # onto the battlefield stay in the library and the library is shuffled instead.
    class PutOntoBattlefieldFromAmong < Choice
      attr_reader :cards

      def initialize(actor:, cards:, filter:, shuffle: false)
        @shuffle = shuffle
        @cards = cards.to_a
        # Applied now, not kept: a lambda can't be copied with Marshal, which arena does to games.
        @choices = @cards.select(&filter)
        super(actor: actor)
      end

      attr_reader :choices

      def resolve!(targets: [])
        targets = Array(targets).uniq
        invalid = targets - choices
        raise ArgumentError, "#{invalid.map(&:name).join(', ')} can't be put onto the battlefield" if invalid.any?

        targets.each { reanimate _1, controller: controller }
        if @shuffle
          controller.shuffle!
        else
          (cards - targets).each(&:move_to_graveyard!)
        end
      end
    end
  end
end
