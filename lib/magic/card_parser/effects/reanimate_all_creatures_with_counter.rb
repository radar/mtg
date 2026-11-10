# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Return each creature card from your graveyard to the battlefield with a finality counter on it. Those creatures
      # are Vampires in addition to their other types." (Shilgengar, Sire of Famine). The Vampire type is permanent
      # (no duration), so it is added to each returned permanent without an end-of-turn expiry.
      class ReanimateAllCreaturesWithCounter < Data.define(:counter, :type)
        include Effect

        LINE = /\AReturn each creature card from your graveyard to the battlefield with an? (?<counter>\w+) counter on it\. Those creatures are (?<type>[A-Z]\w*)s in addition to their other types\.?\z/

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(counter: m[:counter], type: m[:type])
        end

        def resolve_call
          <<~RUBY.chomp
            (controller.graveyard.cards.select(&:creature?).each do |card|
               reanimate(card, controller: controller, counters: { #{counter.inspect} => 1 })
               controller.permanents.find { _1.card == card }&.add_types(T::Creatures[#{type.inspect}], until_eot: false)
             end
             game.tick!)
          RUBY
        end
      end
    end
  end
end
