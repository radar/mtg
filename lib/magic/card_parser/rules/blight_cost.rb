# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # Blighting as an optional additional cost to cast the card (Lorwyn Eclipsed). To blight N is to put N -1/-1
      # counters on a creature you control.
      #
      #   As an additional cost to cast this spell, you may blight 1.  -> kicker_cost: Costs::BlightKicker
      #
      # It uses the kicker plumbing (`Cast#pay_kicker(creature)`), so "If this spell's additional cost was paid, ..."
      # is an ordinary "if this spell was kicked" effect (see EffectList::KICKED). The required forms ("blight 1 or
      # pay {3}", "blight X") aren't parsed.
      class BlightCost < Data.define(:amount)
        include Rule

        LINE = /\AAs an additional cost to cast ~, you may blight (?<amount>\d+)\.?\z/

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(amount: Integer(m[:amount]))
        end

        def body_source
          <<~RUBY
            # You may blight #{amount} as an additional cost to cast this spell.
            def kicker_cost
              @blight_kicker_cost ||= Costs::BlightKicker.new(amount: #{amount})
            end
          RUBY
        end
      end
    end
  end
end
