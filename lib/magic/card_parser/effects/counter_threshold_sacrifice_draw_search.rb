# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Put a collection counter on ~. Then if there are three or more collection counters on it, sacrifice it. If you
      # do, draw a card, then you may search your library for a Plains card, put it onto the battlefield tapped, then
      # shuffle." (Charitable Levy). Adds the counter; at the threshold it sacrifices itself and, if it did, draws and
      # fetches the named basic land.
      class CounterThresholdSacrificeDrawSearch < Data.define(:counter, :threshold, :land)
        include Effect

        LINE = /\Aput an? (?<counter>[a-z]+) counter on ~\. then if there are (?<threshold>\w+) or more \k<counter> counters on it, sacrifice it\. if you do, draw a card, then (?:you )?(?:may )?search your library for an? (?<land>[a-z]+) card, put it onto the battlefield tapped, then shuffle\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(counter: m[:counter].downcase, threshold: Number.parse(m[:threshold]), land: m[:land].capitalize)
        end

        def resolve_call
          <<~RUBY.chomp
            if #{Effect::THIS}.zone&.battlefield?
              add_counter(#{counter.inspect}, to: #{Effect::THIS})
              if #{Effect::THIS}.counters.of_type(Counters[#{counter.inspect}]).count >= #{threshold}
                owner_of_control = controller
                sacrifice(#{Effect::THIS})
                draw_cards(1, player: owner_of_control)
                game.search_library(#{Effect::THIS}, find: #{land.inspect}, to: :battlefield, tapped: true)
              end
            end
          RUBY
        end
      end
    end
  end
end
