module Magic
  module Cards
    AOcelotPride = Creature("A-Ocelot Pride") do
      cost generic: 1, white: 1
      creature_type("Cat")
      keywords :first_strike, :lifelink
      power 1
      toughness 1
    end

    class AOcelotPride < Creature
      class EndStepIfGainedLifeTrigger < TriggeredAbility::BeginningOfEndStep
        def should_perform?
          controllers_end_step? && event_this_turn?(Events::LifeGain) { |e| e.player == controller }
        end

        CatToken = Token.create "Cat" do
          creature_type "Cat"
          power 1
          toughness 1
          colors :white
        end

        def call
          create_token(token: CatToken)
          game.settle!
          if controller.citys_blessing?
            turn = game.current_turn.number
            controller.permanents.select { _1.token? && _1.controlled_since_turn == turn }.each do |token|
              Permanent.token_copy(game: game, owner: controller, card: token.copiable_card)
            end
          end
        end
      end

      def event_handlers = super.merge({ Events::BeginningOfEndStep => EndStepIfGainedLifeTrigger }) { |_, old, new| [*old, *new] }
    end
  end
end
