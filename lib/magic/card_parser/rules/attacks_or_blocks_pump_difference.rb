# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Whenever a creature you control attacks or blocks, it gets +X/+X until end of turn, where X is the difference
      # between its power and toughness." (Doran, Besieged by Time). One trigger class answers both
      # `CreatureAttacked` (the attacker) and `CreatureBlocked` (the blocker).
      class AttacksOrBlocksPumpDifference
        include Rule

        LINE = /\AWhenever a creature you control attacks or blocks, it gets \+X\/\+X until end of turn, where X is the difference between its power and toughness\.?\z/i

        def self.parse(line)
          new if LINE.match(line)
        end

        def kinds = %i[creature]
        def hook = :event_handlers
        def class_base_name = "AttacksOrBlocksPumpTrigger"
        def handled_events = %w[Events::CreatureAttacked Events::CreatureBlocked]

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility
              def should_perform?
                creature.controller == controller
              end

              def call
                difference = (creature.power - creature.toughness).abs
                pump(creature, difference, difference)
              end

              private

              def creature
                event.respond_to?(:blocker) ? event.blocker : event.attacker
              end
            end
          RUBY
        end
      end
    end
  end
end
