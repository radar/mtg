module Magic
  module Cards
    TolarianKraken = Creature("Tolarian Kraken") do
      cost generic: 4, blue: 2
      creature_type "Kraken"
      power 4
      toughness 6
    end

    class TolarianKraken < Creature
      # "When you do, you may tap or untap target creature." The target is chosen as the reflexive trigger goes on the
      # stack (603.12). Tapping or untapping is decided on resolution: answer `resolve_choice!(action: :tap)` or
      # `(action: :untap)`. Declining is `game.skip_choice!`.
      class TapOrUntapChoice < Magic::Choice::Targeted
        def choices = battlefield.creatures

        def choice_amount = 1

        def resolve!(target:)
          game.add_choice(ActionChoice.new(actor:, target:))
        end
      end

      class ActionChoice < Magic::Choice
        def initialize(actor:, target:)
          super(actor:)
          @target = target
        end

        def prompt = "Tap or untap #{@target.name}?"
        def choices = %i[tap untap]

        def resolve!(action:)
          raise ArgumentError, "Choose :tap or :untap" unless choices.include?(action)

          action == :untap ? @target.untap! : @target.tap!
        end

        def decline! = nil
      end

      # "Whenever you draw a card, you may pay {1}."
      class PayChoice < Magic::Choice::PayMana
        def resolve!(**args)
          super(**args)
          game.reflexive_trigger!(TapOrUntapChoice.new(actor:))
        end
      end

      class DrawTrigger < TriggeredAbility
        def should_perform? = event.player == controller

        def call
          choice = PayChoice.new(actor:, mana: { generic: 1 })
          game.add_choice(choice) if choice.can_pay?
        end
      end

      def event_handlers = { Events::CardDraw => DrawTrigger }
    end
  end
end
