# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "You may pay {B} rather than pay this spell's mana cost if there are thirteen or more creatures on the
      # battlefield." (Blasphemous Edict) -> `alternative_cost` (cast with `cast_as(:alternative, ...)`) plus
      # `alternative_cost_unavailable_reason`, which `Actions::Cast::Alternative` checks. The condition is any
      # `Condition` reads.
      class ConditionalAlternativeManaCost < Data.define(:cost, :condition)
        include Rule

        LINE = /\AYou may pay (?<cost>(?:\{[^}]+\})+) rather than pay (?:~|this spell)'s mana cost if (?<condition>.+?)\.?\z/i

        def self.parse(line)
          return unless (m = LINE.match(line))
          return unless (condition = Condition.parse(m[:condition]))

          cost = ManaCost.parse(m[:cost])
          return if cost.key?(:x)

          new(cost:, condition:)
        end

        def kinds = %i[instant sorcery creature]

        def body_source
          <<~RUBY
            def alternative_cost = Costs::Mana.new(#{cost.map { "#{_1}: #{_2}" }.join(', ')})

            def alternative_cost_unavailable_reason(player)
              "the condition for its alternative cost isn't met" unless #{condition}
            end
          RUBY
        end
      end
    end
  end
end
