# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Reveal cards from the top of your library until you reveal X nonland cards, where X is the number of colors
      # among permanents you control. For each of those colors, you may exile a card of that color from among the
      # revealed cards. Then shuffle. You may cast the exiled cards this turn." (Sanar, Innovative First-Year.)
      # `EffectList` binds X and drops the "where" clause, so "those colors" is always the colors among permanents you
      # control. A `Choice` takes `exiles: { color => card }` (at most one card per color); the chosen cards are
      # exiled, the library is shuffled and each exiled card may be cast this turn.
      class RevealUntilExileOnePerColorCastThisTurn < Data.define(:amount)
        include Effect

        LINE = /\AReveal cards from the top of your library until you reveal (?<amount>\w+) nonland cards\. For each of those colors, you may exile a card of that color from among the revealed cards\. Then shuffle\. You may cast the exiled cards this turn\.?\z/i

        def self.parse(text)
          new(amount: Number.parse($~[:amount])) if LINE.match(text)
        end

        def definitions
          <<~RUBY
            class ExileOnePerColorFromRevealed < Magic::Choice
              attr_reader :revealed, :colors

              def initialize(actor:, revealed:, colors:)
                super(actor: actor)
                @revealed = revealed
                @colors = colors
              end

              def choices = revealed

              # exiles: { color => card }, at most one card per color, each card having that color.
              def resolve!(exiles: {})
                exiles.each do |color, card|
                  raise ArgumentError, "\#{color} is not one of the colors" unless colors.include?(color)
                  raise ArgumentError, "\#{card.name} was not revealed" unless revealed.include?(card)
                  raise ArgumentError, "\#{card.name} is not \#{color}" unless card.colors.include?(color)
                end
                cards = exiles.values
                raise ArgumentError, "a card can only be exiled once" unless cards.uniq.count == cards.count

                cards.each do |card|
                  card.exile!
                  game.play_permissions.grant_until_end_of_turn(card:, player: controller)
                end
                controller.library.shuffle!
              end
            end
          RUBY
        end

        def resolve_call
          <<~RUBY.chomp
            (colors = controller.permanents.flat_map { |permanent| permanent.colors.to_a }.uniq
             revealed = []
             nonland_count = 0
             controller.library.each do |card|
               break if nonland_count >= (#{amount})

               revealed << card
               nonland_count += 1 unless card.land?
             end
             if revealed.empty?
               controller.library.shuffle!
             else
               reveal_cards revealed
               game.add_choice(ExileOnePerColorFromRevealed.new(actor: #{THIS}, revealed:, colors:))
             end)
          RUBY
        end
      end
    end
  end
end
