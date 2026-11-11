# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # `You get an emblem with "Whenever a player casts a spell, you create a 2/1 blue Ninja creature token."` (Kaito,
      # Cunning Infiltrator −9): the quoted text is any event trigger `Rules::Trigger` reads, rendered inside a
      # `Magic::Emblem` whose `receive_event` queues it like a permanent's trigger ("you create" reads as "create").
      # The trigger's `actor` is the emblem, so a trigger naming ~ is not supported.
      class TriggeredEmblem < Data.define(:rule)
        include Effect

        LINE = /\AYou get an emblem with "(?<trigger>(?:Whenever|When|At) [^"]+?)\.?"\.?\z/

        def self.parse(text)
          return unless (m = LINE.match(text))
          return if m[:trigger].include?("~")

          rule = Rules::Trigger.parse("#{m[:trigger].sub(/, you create /, ', create ')}.") or return
          return unless rule.kind.hook == :event_handlers && rule.kind.event

          new(rule:)
        end

        def definitions
          name = rule.kind.name
          receive = <<~RUBY
            def receive_event(event)
              return unless event.is_a?(#{rule.kind.event})

              ability = #{name}.new(actor: self, event: event)
              return unless ability.trigger!

              game.queue_triggers? ? game.queue_trigger!(ability) : ability.call
            end
          RUBY
          body = [rule.class_source(name), receive].join("\n").gsub(/^(?=.)/, "  ")
          "class TriggerEmblem < Magic::Emblem\n#{body}end\n"
        end

        def resolve_call = "game.add_emblem(TriggerEmblem.new(game: game, owner: controller))"
      end
    end
  end
end
