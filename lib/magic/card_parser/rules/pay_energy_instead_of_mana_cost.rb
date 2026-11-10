# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "You may cast creature spells with mana value 3 or less by paying {E} rather than paying their mana costs. If you
      # cast a spell this way, you may cast it as though it had flash." (Primal Prayers) -> a static ability answering
      # `alternative_cost_for`, used by casting with `pay_static_alternative: true`.
      class PayEnergyInsteadOfManaCost < Data.define(:amount, :max_mana_value)
        include Rule

        LINE = /\AYou may cast creature spells with mana value (?<mv>\d+) or less by paying (?<energy>(?:\{E\})+) rather than paying their mana costs\. If you cast a spell this way, you may cast it as though it had flash\.?\z/i

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(amount: m[:energy].scan("{E}").size, max_mana_value: m[:mv].to_i)
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "PayEnergyInstead"

        def class_source(name)
          <<~RUBY
            class #{name} < StaticAbility
              def alternative_cost_for(card, player)
                return unless player == controller && card.creature? && card.mana_value <= #{max_mana_value}

                Costs::EnergyAlternativeCost.new(amount: #{amount}, grants_flash: true)
              end
            end
          RUBY
        end
      end
    end
  end
end
