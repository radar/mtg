# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Reinforce N—{cost}": "{cost}, Discard this card: Put N +1/+1 counters on target creature."
      # An activated ability the card has in its owner's hand (`hand_abilities`), like Fowl Strike.
      class Reinforce < Data.define(:amount, :cost, :effect_list)
        include Rule

        LINE = /\AReinforce (?<amount>\d+)\s*[—-]+\s*(?<cost>(?:\{[^}]+\})+)\z/

        def self.parse(line)
          return unless (m = LINE.match(line))

          effect_list = EffectList.parse("Put #{m[:amount]} +1/+1 counters on target creature.") or return
          new(amount: m[:amount].to_i, cost: m[:cost], effect_list:)
        end

        def kinds = %i[instant sorcery]

        def body_source
          costs = "#{cost}, Discard {this}"
          <<~RUBY
            class ReinforceAbility < Magic::ActivatedAbility
              costs #{costs.inspect}

              def description = "Reinforce #{amount}"

              def requirements_met?
                !!source.zone&.hand? && source.owner == controller
              end

            #{effect_list.spell_source(this: "source").gsub(/^(?=.)/, '  ')}end

            def hand_abilities = [ReinforceAbility.new(source: self)]
          RUBY
        end
      end
    end
  end
end
