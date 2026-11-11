# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Creature spells you cast cost {1} less to cast." / "Spells you cast cost
      # {1} less to cast." / "Instant and sorcery spells you cast cost {1} less to
      # cast." / "Noncreature spells ..." A ManaCostAdjustment static ability.
      #
      # "Noncreature spells cost {1} more to cast." (no "you cast") taxes every player's spells.
      #
      # "Colorless spells you cast with mana value 7 or greater cost {1} less to cast."
      #
      # "Creature spells of the chosen type cost {2} less to cast." (Urza's Incubator): every player's
      # spells of the creature type chosen as the permanent entered (`ChooseCreatureType`).
      #
      # "Each creature spell you cast with toughness greater than its power costs {1} less to cast." (Doran,
      # Besieged by Time).
      #
      # "Kithkin spells and Soldier spells you cast cost {1} less to cast." (Ballyrush Banneret): either type.
      class CostReduction < Data.define(:types, :amount, :tax, :min_mana_value, :chosen_type, :top_heavy, :yours)
        include Rule

        LINE = /\A(?:Each )?(?:(?<types>[\w-]+(?: spells)?(?: and [\w-]+)?) )?spells? (?:(?<early_you>you cast )(?=of the chosen type )|(?:you cast )?)(?<chosen>of the chosen type )?(?:you cast )?(?:with mana value (?<min>\d+) or greater )?(?<top_heavy>with toughness greater than its power )?costs? \{(?<amount>\d+|X)\} (?<direction>less|more) to cast(?:, where X is ~'s power)?\.?\z/i

        def initialize(types:, amount:, tax: false, min_mana_value: nil, chosen_type: false, top_heavy: false, yours: false) = super

        # "...cost {X} less to cast, where X is ~'s power" has `amount: :power`.
        def self.parse(line)
          return unless (m = LINE.match(line))

          tax = m[:direction].downcase == "more"
          return if tax && line.include?("you cast")
          return if m[:amount].upcase == "X" && !line.end_with?("where X is ~'s power.", "where X is ~'s power")

          new(types: m[:types]&.downcase&.delete_suffix(" spells")&.sub(" spells and ", " and ")&.split(" and ") || [], amount: m[:amount].upcase == "X" ? :power : m[:amount].to_i, tax:,
                  min_mana_value: m[:min]&.to_i, chosen_type: !m[:chosen].nil?, top_heavy: !m[:top_heavy].nil?, yours: !m[:early_you].nil?)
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
                #{controller_check}(#{condition})
              end
            end
          RUBY
        end

        private

        # "spells you cast" only counts the source's controller; taxes and "of the chosen type" count everyone's, unless
        # it reads "Spells you cast of the chosen type" (Gathering Stone).
        def controller_check = tax || (chosen_type && !yours) ? "" : "(card.controller || card.owner) == source.controller && "

        # The reduction is the source's current power, so `adjustment` is computed when asked.
        def power_class_source(name)
          <<~RUBY
            class #{name} < Abilities::Static::ManaCostAdjustment
              def initialize(source:)
                super(source:, adjustment: {})
              end

              def adjustment = { generic: #{tax ? '' : '-'}source.power }

              def applies_to?(card)
                #{controller_check}(#{condition})
              end
            end
          RUBY
        end

        def condition
          base = types.empty? ? "true" : types.map { type_condition(_1) }.join(" || ")
          base = "(#{base}) && source.chosen_creature_type && card.type?(source.chosen_creature_type)" if chosen_type
          # Only cards (spells): asking a permanent for its toughness here would recurse into its own static abilities.
          base = "(#{base}) && card.is_a?(Card) && card.base_toughness.to_i > card.base_power.to_i" if top_heavy
          min_mana_value ? "(#{base}) && card.mana_value >= #{min_mana_value}" : base
        end

        def type_condition(type)
          return "card.colorless?" if type == "colorless"

          name = type.delete_prefix("non").then { _1[0].upcase + _1[1..] }
          type.start_with?("non") ? "!card.type?(#{name.inspect})" : "card.type?(#{name.inspect})"
        end
      end
    end
  end
end
