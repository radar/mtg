# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "During your turn, you may cast creature spells from among cards you own exiled with ~ by removing three
      # counters from among creatures you control in addition to paying their other costs." (Dawnhand Dissident.) A
      # static ability permits casting the creature cards in `exiled_cards` that you own, on your turn, and attaches the
      # `Costs::RemoveCountersFromCreatures` additional cost (paid with `pay_remove_counters`).
      class CastExiledCreaturesRemovingCounters
        include Rule

        LINE = /\ADuring your turn, you may cast creature spells from among cards you own exiled with ~ by removing (?<amount>\w+) counters from among creatures you control in addition to paying their other costs\.?\z/i

        def self.parse(line)
          return unless (m = LINE.match(line))

          amount = Number.parse(m[:amount]) or return
          new(amount)
        end

        def initialize(amount)
          @amount = amount
        end

        def kinds = Rule::PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "CastExiledCreatures"

        def class_source(name)
          <<~RUBY
            class #{name} < StaticAbility
              # No affordability check: the counters are removed before legality is checked.
              def permits_casting_from_exile?(card, player) = castable?(card, player)

              def additional_cost_for(card, player)
                Costs::RemoveCountersFromCreatures.new(#{@amount}) if card.zone&.exile? && castable?(card, player)
              end

              private

              def castable?(card, player)
                player == controller && game.current_turn.active_player == player &&
                  card.creature? && card.owner == player && @source.exiled_cards.include?(card)
              end
            end
          RUBY
        end
      end
    end
  end
end
