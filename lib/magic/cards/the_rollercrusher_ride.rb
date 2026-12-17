module Magic
  module Cards
    class TheRollercrusherRide < Enchantment
      card_name "The Rollercrusher Ride"
      type T::Super::Legendary, T::Enchantment
      cost x: 1, generic: 2, red: 1

      # "Delirium -- If a source you control would deal noncombat damage to a permanent or player while there are four or
      # more card types among cards in your graveyard, it deals double that damage instead."
      class DeliriumDamageDoubler < ReplacementEffect::DamageDoubler
        def self.registrations = [[Effects::DealDamage, self]]

        def applies?(effect)
          super && receiver.controller.graveyard.delirium?
        end
      end

      def replacement_effects = DeliriumDamageDoubler.registrations

      class DamageChoice < Magic::Choice::Targeted
        def initialize(actor:, amount:)
          super(actor: actor)
          @amount = amount
        end

        def prompt = "Choose up to #{@amount} target creatures. #{actor.name} deals #{@amount} damage to each."

        def choices = battlefield.creatures

        def choice_amount = 0..@amount

        def resolve!(targets: nil, target: nil)
          targets = Array(targets || target)
          raise ArgumentError, "at most #{@amount} creatures may be chosen" if targets.size > @amount

          targets.each { |target| deal_damage(@amount, to: target) }
        end
      end

      # "When The Rollercrusher Ride enters, it deals X damage to each of up to X target creatures."
      class EntersTrigger < TriggeredAbility::EnterTheBattlefield
        def should_perform?
          event.permanent == actor
        end

        # The up to X targets are announced as the trigger goes on the stack (603.3d). With X of 0 there is nothing to
        # target, and nothing happens.
        def target_choice
          x = actor.x_value.to_i
          DamageChoice.new(actor: actor, amount: x) if x.positive?
        end

        def call = nil
      end

      def etb_triggers = [EntersTrigger]
    end
  end
end
