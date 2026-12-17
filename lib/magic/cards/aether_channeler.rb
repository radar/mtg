module Magic
  module Cards
    AetherChanneler = Creature("Aether Channeler") do
      cost generic: 2, blue: 1
      creature_type "Human Wizard"
      power 2
      toughness 1
    end

    class AetherChanneler < Creature
      BirdToken = Token.create "Bird" do
        creature_type "Bird"
        power 1
        toughness 1
        colors :white
        keywords :flying
      end

      # "Return another target nonland permanent to its owner's hand."
      class BounceChoice < Magic::Choice::Targeted
        def prompt = "Return another target nonland permanent to its owner's hand."

        def choices = game.battlefield.permanents.nonland - [actor]
        def choice_amount = 1

        def resolve!(target:)
          bounce(target)
        end
      end

      class ModeChoice < Magic::Choice
        BIRD = :bird
        BOUNCE = :bounce
        DRAW = :draw

        def prompt = "Choose one: create a Bird, return another nonland permanent to its owner's hand, or draw a card."

        def modes
          {
            BIRD => "Create a 1/1 white Bird creature token with flying",
            BOUNCE => "Return another target nonland permanent to its owner's hand",
            DRAW => "Draw a card",
          }
        end

        # The bounce mode's target is announced with the mode (700.2b, 603.3d).
        def target_choice_for(mode) = (BounceChoice.new(actor:) if mode == BOUNCE)

        def resolve!(mode:)
          case mode
          when BIRD then actor.create_token(token:BirdToken)
          when DRAW then draw_card
          else raise ArgumentError, "unknown mode #{mode.inspect}"
          end
        end
      end

      class EntersTrigger < TriggeredAbility::EnterTheBattlefield
        include TriggeredAbility::Modal

        def mode_choice = ModeChoice.new(actor:)
      end

      def etb_triggers = [EntersTrigger]
    end
  end
end
