# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Creature tokens you control have evolve." (Propagator Drone). Each token with evolve triggers on its own, so one
      # trigger on the granting permanent puts a counter on every creature token the controller has that the entering
      # creature out-sizes. Qualifying tokens are recorded when the trigger fires and re-checked on resolution
      # (evolve's intervening "if").
      class TokenEvolve < Data.define
        include Rule

        LINE = /\ACreature tokens you control have evolve\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :event_handlers
        def handled_event = "Events::EnteredTheBattlefield"
        def class_base_name = "TokenEvolveTrigger"

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility::EnterTheBattlefield
              def evolving_tokens
                entering = event.permanent
                return [] unless entering.creature? && entering.controller == controller

                controller.creatures.select do |creature|
                  creature.token? && creature != entering && outsized_by?(entering, creature)
                end
              end

              def outsized_by?(entering, creature)
                entering.power > creature.power || entering.toughness > creature.toughness
              end

              def should_perform? = evolving_tokens.any?

              def trigger!
                @triggered_tokens = evolving_tokens
                @triggered_tokens.any?
              end

              def call
                entering = event.permanent
                (@triggered_tokens || evolving_tokens).each do |token|
                  next unless game.battlefield.permanents.include?(token) && outsized_by?(entering, token)

                  add_counter("+1/+1", to: token)
                end
              end
            end
          RUBY
        end
      end
    end
  end
end
