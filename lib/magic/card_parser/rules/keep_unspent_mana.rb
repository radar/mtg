# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "You don't lose unspent red mana as steps and phases end." (Ashling, Flame Dancer). The engine never empties
      # the mana pool, so this is already true and the rule generates nothing.
      class KeepUnspentMana < Data.define
        include Rule

        LINE = /\AYou don't lose unspent (?:\w+ )?mana as steps and phases end\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end
      end
    end
  end
end
