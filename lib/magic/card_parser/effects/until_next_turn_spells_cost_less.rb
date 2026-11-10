# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Until your next turn, instant and sorcery spells you cast cost {1} less to cast." (Ral, Monsoon Mage's +1).
      # Resolving flags the source with `remember_until_turn_of!(:discounting, controller)`, which clears as the
      # controller's next turn begins. The discount itself is a `ManaCostAdjustment` static ability on the card that
      # only applies while the flag is set; `LoyaltyAbility` adds it through `static_ability_source`.
      class UntilNextTurnSpellsCostLess < Data.define(:types, :amount)
        include Effect

        STATIC_NAME = "UntilNextTurnCostReduction"
        LINE = /\AUntil your next turn, (?<types>[\w-]+(?: and [\w-]+)?) spells you cast cost \{(?<amount>\d+)\} less to cast\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(types: m[:types].downcase.split(" and "), amount: m[:amount].to_i)
        end

        def resolve_call = "#{THIS}.remember_until_turn_of!(:discounting, controller)"

        def static_ability_name = STATIC_NAME

        def static_ability_source
          <<~RUBY
            class #{STATIC_NAME} < Abilities::Static::ManaCostAdjustment
              def initialize(source:)
                super(source:, adjustment: { generic: -#{amount} })
              end

              def applies_to?(card)
                source.state[:discounting] && card.is_a?(Magic::Card) &&
                  (card.controller || card.owner) == source.controller && (#{condition})
              end
            end
          RUBY
        end

        private

        def condition = types.map { type_condition(_1) }.join(" || ")

        def type_condition(type)
          name = type.delete_prefix("non").then { _1[0].upcase + _1[1..] }
          type.start_with?("non") ? "!card.type?(#{name.inspect})" : "card.type?(#{name.inspect})"
        end
      end
    end
  end
end
