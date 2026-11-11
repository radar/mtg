# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Reveal cards from the top of your library until you reveal X permanent cards, where X is the number of colors
      # among permanents you control. Put any number of those permanent cards onto the battlefield, then put the rest of
      # the revealed cards on the bottom of your library in a random order." (Aurora Awakener.) `EffectList` binds X and
      # drops the "where" clause. A `Choice` lists the revealed permanent cards; the unchosen revealed cards go to the
      # bottom in a random order.
      class RevealUntilPermanentsPutOntoBattlefield < Data.define(:amount)
        include Effect

        LINE = /\AReveal cards from the top of your library until you reveal (?<amount>\w+) permanent cards\. Put any number of those permanent cards onto the battlefield, then put the rest of the revealed cards on the bottom of your library in a random order\.?\z/i

        def self.parse(text)
          new(amount: Number.parse($~[:amount])) if LINE.match(text)
        end

        def definitions
          <<~RUBY
            class PutRevealedPermanentsOntoBattlefield < Magic::Choice
              attr_reader :revealed, :permanent_cards

              def initialize(actor:, revealed:, permanent_cards:)
                super(actor: actor)
                @revealed = revealed
                @permanent_cards = permanent_cards
              end

              def choices = permanent_cards

              # cards: the permanent cards to put onto the battlefield (any number, including none).
              def resolve!(cards: [])
                raise ArgumentError, "not a revealed permanent card" unless (cards - permanent_cards).empty?

                cards.each do |card|
                  Permanent.put_onto_battlefield(card: card, game: game, from_zone: card.zone, controller: controller)
                end

                (revealed - cards).shuffle.each do |card|
                  controller.library.remove(card)
                  controller.library.push(card)
                end
              end
            end
          RUBY
        end

        def resolve_call
          <<~RUBY.chomp
            (revealed = []
             permanent_cards = []
             controller.library.each do |card|
               break if permanent_cards.count >= (#{amount})

               revealed << card
               permanent_cards << card if card.permanent?
             end
             unless revealed.empty?
               reveal_cards revealed
               game.add_choice(PutRevealedPermanentsOntoBattlefield.new(actor: #{THIS}, revealed:, permanent_cards:))
             end)
          RUBY
        end
      end
    end
  end
end
