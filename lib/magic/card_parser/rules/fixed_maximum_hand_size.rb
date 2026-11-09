# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Your maximum hand size is five." Marks the card (`fixed_maximum_hand_size`); `Player#maximum_hand_size`
      # uses the smallest such value among its controller's permanents.
      class FixedMaximumHandSize < Data.define(:size)
        include Rule

        LINE = /\AYour maximum hand size is (?<size>\w+)\.?\z/

        def self.parse(line)
          return unless (m = LINE.match(line))

          size = Number.parse(m[:size])
          new(size:) if size
        end

        def kinds = PERMANENT_KINDS
        def body_source = "def fixed_maximum_hand_size = #{size}\n"
      end
    end
  end
end
