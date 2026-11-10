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

        LINE = /\A(?:(?<types>[\w-]+(?: and [\w-]+)?) )?spells (?:you cast )?cost \{(?<amount>\d+|X)\} (?<direction>less|more) to cast(?:, where X is ~'s power)?\.?\z/i

        def initialize(types:, amount:, tax: false) = super

        # "...cost {X} less to cast, where X is ~'s power" has `amount: :power`.
        def self.parse(line)
          return unless (m = LINE.match(line))

          tax = m[:direction].downcase == "more"
          return if tax && line.include?("you cast")
          return if m[:amount].upcase == "X" && !line.end_with?("where X is ~'s power.", "where X is ~'s power")

          new(types: m[:types]&.downcase&.split(" and ") || [], amount: m[:amount].upcase == "X" ? :power : m[:amount].to_i, tax:)
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "CostReduction"

        def class_source(name)
          return power_class_source(name) if amount == :power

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

        # The reduction is the source's current power, so `adjustment` is computed when asked.
        def power_class_source(name)
          <<~RUBY
            class #{name} < Abilities::Static::ManaCostAdjustment
              def initialize(source:)
                super(source:, adjustment: {})
              end

              def adjustment = { generic: #{tax ? '' : '-'}source.power }

              def applies_to?(card)
                #{'(card.controller || card.owner) == source.controller && ' unless tax}(#{condition})
              end
            end
          RUBY
        end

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
