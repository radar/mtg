# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Flashback—{1}{R}, Behold three Elementals." (Kindle the Inner Flame) -> a `flashback` cost plus a
      # `flashback_behold` requirement: the player must control or hold that many cards of the type.
      class FlashbackBehold < Data.define(:cost, :count, :type)
        include Rule

        LINE = /\AFlashback—(?<cost>#{Keywords::MANA}), Behold (?<count>\w+) (?<type>[A-Z]\w+?)s\.?\z/

        def self.parse(line)
          return unless (m = LINE.match(line))

          count = Number::WORDS.index(m[:count].downcase) || (Integer(m[:count], exception: false)) or return
          new(cost: m[:cost], count:, type: m[:type])
        end

        def dsl_lines
          [
            "flashback Costs::Mana.new(#{Keywords.cost_hash(cost)})",
            "flashback_behold #{count}, #{type.inspect}"
          ]
        end
      end
    end
  end
end
