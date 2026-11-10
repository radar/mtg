# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "{T}: Add {C}. If a card is exiled with ~, add {C}{C} instead." (Ugin's Labyrinth) Produces one more mana while
      # the source has a card in `exiled_cards`.
      class TapForManaDoubledWithExiledCard < Data.define(:color)
        include Rule

        LINE = /\A\{T\}: Add \{(?<symbol>[WUBRGC])\}\. If a card is exiled with ~, add \{\k<symbol>\}\{\k<symbol>\} instead\.?\z/i

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(color: ManaCost::SYMBOL_TO_COLOR.fetch(m[:symbol].upcase))
        end

        def hook = :activated_abilities
        def class_base_name = "ManaAbility"

        def class_source(name)
          <<~RUBY
            class #{name} < Magic::TapManaAbility
              def mana_produced = { #{color}: source.exiled_cards.any? ? 2 : 1 }
            end
          RUBY
        end
      end
    end
  end
end
