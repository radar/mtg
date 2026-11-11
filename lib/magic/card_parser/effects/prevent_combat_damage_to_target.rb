# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Prevent all combat damage that would be dealt to it this turn." (Fleeting Flight), also "... to target
      # creature this turn." -> `Permanent#prevent_combat_damage_to_this_turn!`, which `Effects::DealCombatDamage`
      # checks.
      class PreventCombatDamageToTarget < Data.define(:reference)
        include Effect

        LINE = /\APrevent all combat damage that would be dealt to #{PermanentTarget::REFERENCE} this turn\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))
          return if m[:kind] && !PermanentTarget.creature?(m)

          new(reference: PermanentTarget.reference(m))
        end

        def target_choices = reference.choices
        def earlier_target? = reference.earlier_target?
        def optional_target? = !!reference.optional

        def resolve_call = "#{reference.object}.prevent_combat_damage_to_this_turn!"
      end
    end
  end
end
