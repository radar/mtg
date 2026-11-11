module Magic
  class Choice
    # "Look at the top N cards of your library. You may reveal a <filter> card from among
    # them and put it into your hand. Put the rest on the bottom of your library in a
    # random order." The cards looked at are fixed when the choice is created.
    #
    # `to: :battlefield` puts the revealed card onto the battlefield under the chooser's control instead ("... and put it
    # onto the battlefield", Loot, Exuberant Explorer).
    class LookAtTopCards < Choice
      attr_reader :amount, :looked_at, :prompt

      # counter_on: a permanent that gets a +1/+1 counter when no card is put into your hand.
      def initialize(actor:, amount:, filter:, prompt: nil, counter_on: nil, to: :hand)
        @prompt = prompt
        @counter_on = counter_on
        @amount = amount
        @to = to
        super(actor: actor)
        @looked_at = chooser.library.first(amount)
        # Applied now, not kept: a lambda can't be copied with Marshal, which arena does to games.
        @choices = filter ? looked_at.select(&filter) : looked_at
      end

      attr_reader :choices

      # Taking no card still puts the rest on the bottom (and runs whatever follows).
      def decline! = resolve!(target: nil)

      # target: the card to reveal and put into hand, or nil to take none.
      def resolve!(target: nil)
        raise ArgumentError, "#{target.name} is not a valid choice" if target && !choices.include?(target)

        if target
          reveal_cards [target]
          @to == :battlefield ? reanimate(target, controller: chooser) : target.move_to_hand!
        else
          @counter_on&.add_counter(Counters::Plus1Plus1)
        end

        (looked_at - [target]).shuffle.each do |card|
          chooser.library.remove(card)
          chooser.library.push(card)
        end
      end
    end
  end
end
