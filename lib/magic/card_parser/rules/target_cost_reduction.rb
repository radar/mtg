# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "This spell costs {3} less to cast if it targets a tapped creature." (Luminous Rebuke) ->
      # `cost_change_for_targets(targets)`, which `Actions::Cast#targeting` reads once the targets are chosen, like
      # the hand-written Seized from Slumber. The target may be tapped, untapped or attacking, and a creature,
      # planeswalker, artifact, enchantment, land or permanent.
      class TargetCostReduction < Data.define(:amount, :state, :kind)
        include Rule

        STATES = { "tapped" => "target.tapped?", "untapped" => "target.untapped?",
                   "attacking" => "game.current_turn.attacking?(target)" }.freeze
        KINDS = %w[creature planeswalker artifact enchantment land permanent].freeze
        LINE = /\A~ costs \{(?<amount>\d+)\} less to cast if it targets an? (?:(?<state>#{STATES.keys.join('|')}) )?(?<kind>#{KINDS.join('|')})\.?\z/i

        def self.parse(line)
          return unless (m = LINE.match(line))
          return unless m[:state]

          new(amount: m[:amount].to_i, state: m[:state].downcase, kind: m[:kind].downcase)
        end

        def kinds = %i[instant sorcery]

        def body_source
          checks = ["target.is_a?(Magic::Permanent)"]
          checks << "target.#{kind}?" unless kind == "permanent"
          checks << STATES.fetch(state)
          <<~RUBY
            def cost_change_for_targets(targets)
              target = targets.first
              #{checks.join(' && ')} ? -#{amount} : 0
            end
          RUBY
        end
      end
    end
  end
end
