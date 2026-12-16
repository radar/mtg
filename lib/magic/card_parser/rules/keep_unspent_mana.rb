# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      class KeepUnspentMana < Data.define(:color)
        include Rule

        LINE = /\AYou don't lose unspent (?:(white|blue|black|red|green|colorless) )?mana as steps and phases end\.?\z/i

        def self.parse(line)
          match = LINE.match(line)
          new(color: match[1]&.downcase&.to_sym) if match
        end

        def kinds = PERMANENT_KINDS

        def body_source
          color ? "def keeps_mana?(color) = color == #{color.inspect}\n" : "def keeps_mana?(_color) = true\n"
        end
      end
    end
  end
end
