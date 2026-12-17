module Magic
  module Cards
    GetOut = Instant("Get Out") do
      cost blue: 2
    end

    class GetOut < Instant
      # Counter target creature or enchantment spell.
      class CounterCreatureOrEnchantment < Mode
        def target_choices
          game.stack.spells.select { |spell| spell.card.creature? || spell.card.enchantment? }
        end

        def resolve!(target:)
          counter_spell(target)
        end
      end

      # Return one or two target creatures and/or enchantments you own to your hand.
      class ReturnToHand < Mode
        def target_choices
          battlefield.select { |permanent| (permanent.creature? || permanent.enchantment?) && permanent.owner == controller }
        end

        def resolve!(targets:)
          Permanent.move_together(targets.first(2)) { bounce(_1) }
        end
      end

      modes CounterCreatureOrEnchantment, ReturnToHand
      choose_modes 1
    end
  end
end
