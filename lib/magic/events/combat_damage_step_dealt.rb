module Magic
  module Events
    # One per creature after a combat damage step's damage is dealt (rule 510.2: all of it at once): `damage` is the
    # total combat damage `source` dealt in that step, `targets` what it was dealt to. "Whenever a creature deals combat
    # damage" triggers once per step on this, however the damage was divided (a trampler hitting a blocker and a
    # player). Double strike gives one per damage step. `Events::CombatDamageDealt` still fires per recipient.
    class CombatDamageStepDealt
      attr_reader :source, :targets, :damage

      def initialize(source:, targets:, damage:)
        @source = source
        @targets = targets
        @damage = damage
      end

      def inspect
        "#<Events::CombatDamageStepDealt source: #{source}, targets: #{targets}, damage: #{damage}>"
      end
    end
  end
end
