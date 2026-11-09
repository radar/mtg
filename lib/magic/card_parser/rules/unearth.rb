# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Unearth {R}": {R}: return this card from your graveyard to the battlefield. It gains haste. Exile it at the
      # beginning of the next end step or if it would leave the battlefield. Activate only as a sorcery.
      class Unearth < Data.define(:cost)
        include Rule

        def self.parse(line)
          new(cost: $~[:cost]) if (m = /\AUnearth (?<cost>(?:\{[^}]+\})+)\z/i.match(line))
        end

        def kinds = %i[creature]
        def hook = :graveyard_abilities
        def class_base_name = "UnearthAbility"

        def body_source
          <<~RUBY
            class UnearthExileAtEndStep < TriggeredAbility::BeginningOfEndStep
              def call = actor.exile!
            end
          RUBY
        end

        def class_source(name)
          <<~RUBY
            class #{name} < Magic::ActivatedAbility
              costs #{cost.inspect}

              activate_from_graveyard_as_sorcery

              def resolve!
                permanent = source.resolve!
                return unless permanent.is_a?(Permanent)

                permanent.grant_haste!
                permanent.register_turn_trigger(Events::BeginningOfEndStep, UnearthExileAtEndStep)
                permanent.register_turn_replacement(Effects::MovePermanentZone, ReplacementEffect::ExileInsteadOfLeaving)
              end
            end
          RUBY
        end
      end
    end
  end
end
