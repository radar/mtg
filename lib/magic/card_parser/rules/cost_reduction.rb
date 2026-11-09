# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Creature spells you cast cost {1} less to cast." / "Spells you cast cost
      # {1} less to cast." / "Instant and sorcery spells you cast cost {1} less to
      # cast." / "Noncreature spells ..." A ManaCostAdjustment static ability.
      #
      # "Noncreature spells cost {1} more to cast." (no "you cast") taxes every player's spells.
      class CostReduction < Data.define(:types, :amount, :tax)
        include Rule

        LINE = /\A(?:(?<types>[\w-]+(?: and [\w-]+)?) )?spells (?:you cast )?cost \{(?<amount>\d+)\} (?<direction>less|more) to cast\.?\z/i

        def initialize(types:, amount:, tax: false) = super

        def self.parse(line)
          return unless (m = LINE.match(line))

          tax = m[:direction].downcase == "more"
          return if tax && line.include?("you cast")

          new(types: m[:types]&.downcase&.split(" and ") || [], amount: m[:amount].to_i, tax:)
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "CostReduction"

        def class_source(name)
          <<~RUBY
            class #{name} < Abilities::Static::ManaCostAdjustment
              def initialize(source:)
                super(source:, adjustment: { generic: #{tax ? '' : '-'}#{amount} })
              end

              def applies_to?(card)
                #{'(card.controller || card.owner) == source.controller && ' unless tax}(#{condition})
              end
            end
          RUBY
        end

        private

        def condition
          return "true" if types.empty?

          types.map do |type|
            name = type.delete_prefix("non").then { _1[0].upcase + _1[1..] }
            type.start_with?("non") ? "!card.type?(#{name.inspect})" : "card.type?(#{name.inspect})"
          end.join(" || ")
        end
      end
    end
  end
end
