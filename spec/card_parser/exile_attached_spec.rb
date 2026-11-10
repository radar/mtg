# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser generated 'Exile enchanted creature.' ability" do
  include CardParserHelpers
  include_context "two player game"

  before { go_to_main_phase! }

  let!(:bear) { ResolvePermanent("Grizzly Bears", owner: p2) }

  it "exiles the enchanted creature" do
    aura_class = load_card(<<~TEXT)
      Test Exiler {1}{U}
      Enchantment — Aura
      Enchant creature
      {2}{C}: Exile enchanted creature.
    TEXT
    aura_card = aura_class.new(game: game, owner: p1)
    p1.hand.add(aura_card)
    p1.add_mana(blue: 2)
    p1.cast(card: aura_card) { _1.pay_mana(generic: { blue: 1 }, blue: 1).targeting(bear) }
    game.stack.resolve!
    game.settle!

    aura = p1.enchantments.first
    p1.add_mana(colorless: 3)
    p1.activate_ability(ability: aura.activated_abilities.first) { _1.pay_mana(generic: { colorless: 2 }, colorless: 1) }
    game.stack.resolve!
    game.settle!

    expect(p2.creatures).not_to include(bear)
    expect(game.exile.cards.map(&:name)).to include("Grizzly Bears")
  end
end
