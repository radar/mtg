# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "~ deals that much damage to that permanent." after "pay any amount of {E}".
      class DamageEqualToEnergyPaid < Data.define
        include Effect

        LINE = /\A(?:~|[A-Z][\w' ,-]*?) deals that much damage to that (?:permanent|creature)\.?\z/

        def self.parse(text)
          new if LINE.match?(text)
        end

        def earlier_target? = true
        def resolve_call = "deal_damage(energy_paid, to: target) if energy_paid.positive?"
      end
    end
  end
end
