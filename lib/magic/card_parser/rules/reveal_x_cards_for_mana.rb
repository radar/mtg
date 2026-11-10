# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "{T}: Reveal any number of cards with {X} in their mana cost in your hand. Add {C}{C} for each card revealed this
      # way. Spend this mana only on costs that contain {X}." (Rosheen, Roaring Prophet) -> a tap mana ability that asks
      # which cards to reveal, then adds restricted colorless mana (`ManaRestriction::CostsWithX`).
      class RevealXCardsForMana < Data.define(:per_card)
        include Rule

        LINE = /\A\{T\}: Reveal any number of cards with \{X\} in their mana cost in your hand\. Add (?<mana>(?:\{C\})+) for each card revealed this way\. Spend this mana only on costs that contain \{X\}\.?\z/i

        def self.parse(line)
          new(per_card: $~[:mana].scan("{C}").size) if LINE.match(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :activated_abilities
        def class_base_name = "RevealForMana"

        def class_source(name)
          <<~RUBY
            class #{name} < Magic::TapManaAbility
              class RevealChoice < Magic::Choice
                def choices = hand.cards.select { !!_1.cost&.cost&.key?(:x) }

                def resolve!(targets: [])
                  revealed = targets.to_a
                  invalid = revealed.reject { choices.include?(_1) }
                  raise ArgumentError, "\#{invalid.first.name} is not a valid choice" if invalid.any?
                  raise ArgumentError, "cards must be distinct" if revealed.uniq.size != revealed.size
                  return if revealed.empty?

                  controller.add_mana({ colorless: revealed.size * #{per_card} }, restriction: ManaRestriction::CostsWithX.new)
                end

                def decline!
                end
              end

              def resolve!
                game.choices.add(RevealChoice.new(actor: source))
              end
            end
          RUBY
        end
      end
    end
  end
end
