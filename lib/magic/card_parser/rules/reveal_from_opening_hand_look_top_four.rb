# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "You may reveal ~ from your opening hand. If you do, at the beginning of your first upkeep, look at the top four
      # cards of your library. You may put one of those cards back on top of your library. Exile the rest." (Devourer of
      # Destiny) -> `reveals_from_opening_hand` plus an `opening_hand_reveal_effect` that queues a choice of which of the top
      # four cards to keep (none to exile all four).
      class RevealFromOpeningHandLookTopFour < Data.define
        include Rule

        LINE = /\AYou may reveal ~ from your opening hand\. If you do, at the beginning of your first upkeep, look at the top four cards of your library\. You may put one of those cards back on top of your library\. Exile the rest\.?\z/

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def dsl_lines = ["reveals_from_opening_hand"]

        def body_source
          <<~RUBY
            class TopFourChoice < Magic::Choice
              attr_reader :looked_at

              def initialize(actor:)
                super
                @looked_at = chooser.library.first(4)
              end

              def choices = looked_at

              # target: the card to put back on top, or nil to exile all four.
              def resolve!(target: nil)
                raise ArgumentError, "\#{target.name} is not one of the top four cards" if target && !looked_at.include?(target)

                (looked_at - [target]).each { |card| card.exile! }
              end
            end

            def opening_hand_reveal_effect(game:, player:)
              game.add_choice(TopFourChoice.new(actor: self))
            end
          RUBY
        end
      end
    end
  end
end
