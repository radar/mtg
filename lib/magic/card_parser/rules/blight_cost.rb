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
      # is an ordinary "if this spell was kicked" effect (see EffectList::KICKED).
      #
      #   As an additional cost to cast this spell, blight 1 or pay {3}.  -> additional_costs: Costs::BlightOrMana
      #
      # Pay that one with `Cast#pay_blight_or_mana(creature_or_mana_payment)`. "blight X" isn't parsed.
      class BlightCost < Data.define(:amount, :mana)
        include Rule

        LINE = /\AAs an additional cost to cast ~, you may blight (?<amount>\d+)\.?\z/
        REQUIRED = /\AAs an additional cost to cast ~, blight (?<amount>\d+) or pay (?<mana>(?:\{[^}]+\})+)\.?\z/

        X_COST = /\AAs an additional cost to cast ~, blight X\. X can't be greater than the greatest toughness among creatures you control\.?\z/

        def self.parse(line)
          return new(amount: :x, mana: nil) if X_COST.match?(line)

          if (m = REQUIRED.match(line))
            new(amount: Integer(m[:amount]), mana: ManaCost.parse(m[:mana]))
          elsif (m = LINE.match(line))
            new(amount: Integer(m[:amount]), mana: nil)
          end
        end

        def body_source
          return x_source if amount == :x
          return required_source if mana

          <<~RUBY
            # You may blight #{amount} as an additional cost to cast this spell.
            def kicker_cost
              @blight_kicker_cost ||= Costs::BlightKicker.new(amount: #{amount})
            end
          RUBY
        end

        # Pay with `Cast#pay_blight_x(creature, x)`; the spell's effects read X as `value_for_x`.
        def x_source
          <<~RUBY
            # As an additional cost to cast this spell, blight X.
            def additional_costs
              [Costs::BlightX.new(self)]
            end
          RUBY
        end

        def required_source
          <<~RUBY
            # As an additional cost to cast this spell, blight #{amount} or pay mana.
            def additional_costs
              [Costs::BlightOrMana.new(self, blight_amount: #{amount}, mana_cost: #{mana.inspect})]
            end
          RUBY
        end
      end
    end
  end
end
