# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Remove a counter from another target permanent or opponent." (Etched Slith): the first counter on the
      # target is removed, of whatever type. Does nothing if the target has none.
      class RemoveCounterFromTarget < Data.define(:another)
        include Effect

        LINE = /\ARemove a counter from (?<another>another )?target permanent or opponent\.?\z/i

        def self.parse(text)
          new(another: !$~[:another].nil?) if LINE.match(text)
        end

        def target_choices
          permanents = another ? "(battlefield.permanents - [#{Effect::THIS}])" : "battlefield.permanents.to_a"
          "(#{permanents} + game.opponents(controller))"
        end

        def resolve_call
          <<~RUBY.chomp
            counter = target.counters.first
            if counter
              if target.is_a?(Player)
                target.counters.remove_first(counter.class)
              else
                target.remove_counter(counter_type: counter.class)
              end
            end
          RUBY
        end
      end
    end
  end
end
