# frozen_string_literal: true

module Magic
  # The card types a count like "the number of card types among cards in your graveyard" looks at.
  module CardTypes
    ALL = %w[Artifact Battle Creature Enchantment Instant Kindred Land Planeswalker Sorcery].freeze

    # The distinct card types among `cards`.
    def self.among(cards)
      cards.flat_map { |card| ALL.select { card.type?(_1) } }.uniq
    end
  end
end
