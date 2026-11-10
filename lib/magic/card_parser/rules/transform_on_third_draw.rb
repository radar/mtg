# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "When you draw your third card in a turn, exile ~, then return her to the battlefield transformed under her
      # owner's control." (Tamiyo, Inquisitive Student) A `CardDraw` handler that fires on the controller's third draw
      # of the turn and calls `Permanent#exile_and_return_transformed!`.
      class TransformOnThirdDraw < Data.define
        include Rule

        LINE = /\AWhen you draw your third card in a turn, exile ~, then return (?:him|her|it|them) to the battlefield transformed under (?:his|her|its|their) owner's control\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :event_handlers
        def class_base_name = "ThirdCardTransformTrigger"
        def handled_event = "Events::CardDraw"

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility
              def should_perform?
                you? && game.current_turn.events.count { |e| e.is_a?(Events::CardDraw) && e.player == event.player } == 3
              end

              def call = actor.exile_and_return_transformed!
            end
          RUBY
        end
      end
    end
  end
end
