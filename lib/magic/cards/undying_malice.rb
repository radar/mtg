module Magic
  module Cards
    UndyingMalice = Instant("Undying Malice") do
      cost black: 1
    end

    class UndyingMalice < Instant
      class GrantedDiesReturnTrigger < TriggeredAbility
        def should_perform? = this?

        def call
          card = actor.card
          come_back = ->(zone) { Permanent.put_onto_battlefield(game:, card:, from_zone: zone, enters_tapped: true, counters: { "+1/+1" => 1 }) }
          if card.zone&.graveyard?
            come_back.call(card.zone)
          elsif !actor.token? && !game.queue_triggers?
            OnCardMoved.listen(game:, card:) { |zone| come_back.call(zone) if zone.graveyard? }
          end
        end
      end

      def target_choices
        battlefield.creatures
      end

      def resolve!(target:)
        target.register_turn_trigger(Events::CreatureDied, GrantedDiesReturnTrigger)
      end
    end
  end
end
