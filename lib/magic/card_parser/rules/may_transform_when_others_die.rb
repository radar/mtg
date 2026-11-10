# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Whenever one or more other Cats you control die, you may exile ~, then return him to the battlefield
      # transformed under his owner's control." (Ajani, Nacatl Pariah) An `Events::CreatureDied` handler that queues a
      # `Choice::May` once however many matching creatures die together; accepting calls
      # `Permanent#exile_and_return_transformed!` if the permanent is still on the battlefield.
      class MayTransformWhenOthersDie < Data.define(:type)
        include Rule

        LINE = /\AWhenever one or more other (?<type>[A-Z][a-z]+)s you control die, you may exile ~, then return (?:him|her|it|them) to the battlefield transformed under (?:his|her|its|their) owner's control\.?\z/

        def self.parse(line)
          m = LINE.match(line)
          new(type: m[:type]) if m
        end

        def kinds = PERMANENT_KINDS
        def hook = :event_handlers
        def class_base_name = "OtherDiesTransformTrigger"
        def handled_event = "Events::CreatureDied"

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility::Death
              class TransformChoice < Magic::Choice::May
                def prompt = "Exile it, then return it transformed?"

                def resolve!
                  actor.exile_and_return_transformed! if actor.zone&.battlefield?
                end
              end

              def should_perform?
                event.permanent != actor && event.controller == controller && event.permanent.type?(#{type.inspect}) && !already_queued?
              end

              def call
                game.add_choice(TransformChoice.new(actor:)) if actor.zone&.battlefield?
              end

              private

              def already_queued?
                [*game.pending_triggers, *game.stack.abilities].any? { _1.is_a?(self.class) && _1.actor == actor }
              end
            end
          RUBY
        end
      end
    end
  end
end
