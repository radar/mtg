# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Spells with the chosen name cost {3} more to cast." (Disruptor Flute) Taxes every player's spells whose name
      # matches `chosen_card_name` (set by `ChooseCardName`); does nothing until a name is chosen.
      class ChosenNameCostIncrease < Data.define(:amount)
        include Rule

        LINE = /\ASpells with the chosen name cost \{(?<amount>\d+)\} more to cast\.?\z/i

        def self.parse(line)
          m = LINE.match(line)
          new(amount: m[:amount].to_i) if m
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "ChosenNameCostIncrease"

        def class_source(name)
          <<~RUBY
            class #{name} < Abilities::Static::ManaCostAdjustment
              def initialize(source:)
                @source = source
                @adjustment = { generic: #{amount} }
              end

              def applies_to?(card)
                name = source.chosen_card_name
                card.is_a?(Card) && name && card.name == name
              end
            end
          RUBY
        end
      end
    end
  end
end
