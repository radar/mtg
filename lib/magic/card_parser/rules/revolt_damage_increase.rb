# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "As long as a permanent left the battlefield under your control this turn, if a source you control would deal
      # noncombat damage to an opponent or a permanent an opponent controls, it deals that much damage plus 2
      # instead." (Aether Revolt) -> a `ReplacementEffect::DamageIncreaser` on `Effects::DealDamage` that only applies
      # once a permanent has left the battlefield under its controller this turn.
      class RevoltDamageIncrease < Data.define(:increase)
        include Rule

        LINE = /\AAs long as a permanent left the battlefield under your control this turn, if a source you control would deal noncombat damage to an opponent or a permanent an opponent controls, it deals that much damage plus (?<n>\w+) instead\.?\z/i

        def self.parse(line)
          new(increase: Number.parse($~[:n])) if LINE.match(line)
        end

        def kinds = PERMANENT_KINDS

        def body_source
          <<~RUBY
            class DamageBoost < ReplacementEffect::DamageIncreaser
              def self.registrations = [[Effects::DealDamage, self]]

              def increase = #{increase}

              def applies?(effect) = revolt? && super

              private

              def revolt?
                receiver.game.current_turn.events.any? do |event|
                  event.is_a?(Events::LeftTheBattlefield) && event.permanent.controller == receiver.controller
                end
              end

              def recipient_applies?(target) = damaged_player(target) != receiver.controller
            end

            def replacement_effects = DamageBoost.registrations
          RUBY
        end
      end
    end
  end
end
