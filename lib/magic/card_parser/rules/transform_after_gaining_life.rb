# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "At the beginning of each of your postcombat main phases, if you gained 3 or more life this turn, exile ~, then
      # return him to the battlefield transformed under his owner's control." (Sorin of House Markov) An
      # `Events::SecondMainPhase` handler checking the controller's life gained this turn, then calling
      # `Permanent#exile_and_return_transformed!`.
      class TransformAfterGainingLife < Data.define(:amount)
        include Rule

        LINE = /\AAt the beginning of each of your postcombat main phases, if you gained (?<amount>\d+) or more life this turn, exile ~, then return (?:him|her|it|them) to the battlefield transformed under (?:his|her|its|their) owner's control\.?\z/i

        def self.parse(line)
          m = LINE.match(line)
          new(amount: m[:amount].to_i) if m
        end

        def kinds = PERMANENT_KINDS
        def hook = :event_handlers
        def class_base_name = "PostcombatTransformTrigger"
        def handled_event = "Events::SecondMainPhase"

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility
              def should_perform? = event.active_player == controller && life_gained_by(controller) >= #{amount}

              def call = actor.exile_and_return_transformed!
            end
          RUBY
        end
      end
    end
  end
end
