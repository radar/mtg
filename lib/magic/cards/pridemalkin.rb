module Magic
  module Cards
    class Pridemalkin < Creature
      card_name "Pridemalkin"
      cost "{2}{G}"
      creature_type "Cat"
      power 2
      toughness 1

      # "put a +1/+1 counter on target creature you control"
      class Choice < Magic::Choice::Targeted
        def choices = game.battlefield.by_any_type(T::Creature).controlled_by(controller)
        def choice_amount = 1

        def resolve!(target:)
          actor.trigger_effect(
            :add_counter,
            source: actor,
            target: target,
            counter_type: "+1/+1"
          )
        end
      end

      enters_the_battlefield_targeting do
        Choice.new(actor: actor)
      end

      class TrampleAddition < Abilities::Static::KeywordGrant
        keyword_grants Keywords::TRAMPLE

        def applies_to?(permanent)
          permanent.counters.of_type(Magic::Counters::Plus1Plus1).any?
        end

        def applicable_targets
          source.controller.creatures
        end
      end

      def static_abilities = [TrampleAddition]
    end
  end
end
