# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Until your next turn, whenever a creature attacks you or a planeswalker you control, it gets -2/-0 until end
      # of turn." (Tamiyo Meets the Story Circle I). A delayed trigger (`Game#add_delayed_trigger`), so it outlives
      # whatever created it; the `AttackTrigger` class is defined next to the effect's other definitions.
      class AttackersShrinkUntilNextTurn < Data.define(:power, :toughness)
        include Effect

        LINE = %r{\AUntil your next turn, whenever a creature attacks you or a planeswalker you control, it gets (?<power>[+-]\d+)/(?<toughness>[+-]\d+) until end of turn\.?\z}i

        def self.parse(text)
          new(power: $~[:power].to_i, toughness: $~[:toughness].to_i) if LINE.match(text)
        end

        def definitions
          <<~RUBY
            class AttackTrigger < TriggeredAbility
              def controller = actor.controller

              def should_perform?
                target = event.target
                target == controller || (target.is_a?(Permanent) && target.planeswalker? && target.controller == controller)
              end

              def call
                pump(event.attacker, #{power}, #{toughness})
              end
            end
          RUBY
        end

        def resolve_call
          "game.add_delayed_trigger(source: #{THIS}, event_class: Events::CreatureAttacked, trigger_class: AttackTrigger, until_turn_of: controller)"
        end
      end
    end
  end
end
