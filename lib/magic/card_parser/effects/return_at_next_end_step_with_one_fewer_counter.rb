# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "return it to the battlefield with one fewer revival counter on it at the beginning of the next end step."
      # (Nine-Lives Familiar, in a dies trigger, where "it" is the card that died: `event.permanent.card`). A
      # `DelayedReturn` from the graveyard; the counters are what the permanent last had, less one, put on once it
      # has entered (as `TriggeredAbility::Undying` does). Nothing comes back if the card has left the graveyard.
      class ReturnAtNextEndStepWithOneFewerCounter < Data.define(:counter)
        include Effect

        LINE = %r{\AReturn it to the battlefield(?: under its owner's control)? with one fewer (?<counter>[\w+/-]+) counters? on it at the beginning of the next end step\.?\z}i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(counter: "Counters::#{Magic::Counters[m[:counter].downcase].name.split('::').last}")
        end

        def resolve_call
          <<~RUBY.chomp
            remaining = event.permanent.counters.of_type(#{counter}).count - 1
            game.subscribe(DelayedReturn.new(game: game, cards: [event.permanent.card], from: :graveyard, counters: remaining.positive? ? { #{counter} => remaining } : {}))
          RUBY
        end
      end
    end
  end
end
