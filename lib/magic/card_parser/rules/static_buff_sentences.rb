# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # Several `StaticBuff` sentences on one line: "As long as your life total is greater than your starting life
      # total, ~ gets +1/+1 and has menace. ~ gets an additional +5/+5 as long as your life total is at least 10
      # greater than your starting life total." (Elenda, Saint of Dusk). Each sentence must be a StaticBuff on its own
      # ("gets an additional" reads as "gets"); `merge` hands them all to StaticBuff.
      class StaticBuffSentences < Data.define(:buffs)
        include Rule

        def self.parse(line)
          sentences = line.split(/(?<=\.) (?=\S)/)
          return if sentences.size < 2

          buffs = sentences.map { StaticBuff.parse(_1.sub(/\b(gets?) an additional /, '\1 ')) }
          new(buffs:) if buffs.all?
        end

        def self.merge(rules) = StaticBuff.merge(rules.flat_map(&:buffs))
      end
    end
  end
end
