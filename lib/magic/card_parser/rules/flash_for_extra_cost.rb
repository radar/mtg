# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "You may cast ~ as though it had flash if you pay {2} more to cast it." (Harbinger of the Tides) -> the
      # `flash_extra_cost generic: 2` macro; `Actions::Cast#pay_for_flash` adds the cost and allows instant speed.
      class FlashForExtraCost < Data.define(:cost)
        include Rule

        LINE = /\AYou may cast ~ as though it had flash if you pay (?<cost>(?:\{[^}]+\})+) more to cast it\.?\z/

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(cost: ManaCost.parse(m[:cost]))
        end

        def dsl_lines = ["flash_extra_cost #{cost.map { |key, amount| "#{key}: #{amount}" }.join(', ')}"]
      end
    end
  end
end
