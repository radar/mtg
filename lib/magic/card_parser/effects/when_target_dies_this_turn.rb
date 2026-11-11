# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "When that creature dies this turn, create a 2/2 black and green Elf creature token." (Scarblade's Malice).
      # A delayed trigger (`Game#add_delayed_trigger`) on `Events::CreatureDied` that only reacts to the earlier
      # target. The target reaches the trigger through a subclass that defines `watched`; the inner effect (which must
      # not need a target of its own) runs in the trigger's `call`, and its definitions (a token class, say) are
      # emitted beside the trigger.
      class WhenTargetDiesThisTurn < Data.define(:effect)
        include Effect

        LINE = /\AWhen (?:that creature|it) dies this turn, (?<effect>.+)\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          effect = Effect.parse(m[:effect]) or return
          new(effect:) if effect.target_choices.nil? && !effect.earlier_target?
        end

        def earlier_target? = true

        def definitions
          [effect.definitions, <<~RUBY].compact.join("\n")
            class TargetDiesTrigger < TriggeredAbility
              def should_perform?
                event.permanent == watched
              end

              def call
            #{effect.resolve_call.lines.map { "    #{_1.chomp}\n" }.join}  end
            end
          RUBY
        end

        def resolve_call
          <<~RUBY.chomp
            watched = target
            trigger_class = Class.new(TargetDiesTrigger) { define_method(:watched) { watched } }
            game.add_delayed_trigger(source: #{THIS}, event_class: Events::CreatureDied, trigger_class:)
          RUBY
        end
      end
    end
  end
end
