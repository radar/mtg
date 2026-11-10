# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Whenever ~ or another creature you control enters, if it entered from your graveyard or you cast it from your
      # graveyard, you may pay {G}. If you do, exile ~, then return it to the battlefield transformed under its owner's
      # control." (Grist, Voracious Larva). A `TriggeredAbility::EnterTheBattlefield` that checks the entering
      # permanent's `entered_from_zone` (a spell cast from the graveyard enters from it too) and queues a
      # `Choice::PayToTransform` whose `transform!` is `Permanent#exile_and_return_transformed!`.
      class PayToReturnTransformedOnGraveyardEntry < Data.define(:mana)
        include Rule

        LINE = /\AWhenever ~ or another creature you control enters, if it entered from your graveyard or you cast it from your graveyard, you may pay (?<cost>(?:\{[^}]+\})+)\. If you do, exile ~, then return it to the battlefield transformed under (?:his|her|its|their) owner's control\.?\z/i

        def self.parse(line)
          new(mana: ManaCost.parse($~[:cost])) if LINE.match(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :event_handlers
        def class_base_name = "GraveyardEntryTransformTrigger"
        def handled_event = "Events::EnteredTheBattlefield"

        def class_source(name)
          args = mana.map { |color, amount| "#{color}: #{amount}" }.join(", ")
          <<~RUBY
            class #{name} < TriggeredAbility::EnterTheBattlefield
              class TransformChoice < Magic::Choice::PayToTransform
                def transform!
                  actor.exile_and_return_transformed! if actor.zone&.battlefield?
                end
              end

              def should_perform?
                permanent = event.permanent
                permanent.creature? && permanent.controller == controller && permanent.entered_from_zone&.graveyard?
              end

              def call
                mana = { #{args} }
                game.choices.add(TransformChoice.new(actor:, mana:)) if Costs::Mana.new(mana).can_pay?(controller)
              end
            end
          RUBY
        end
      end
    end
  end
end
