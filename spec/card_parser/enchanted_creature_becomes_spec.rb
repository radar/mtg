# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser generated Auras that transform the enchanted creature" do
  include CardParserHelpers
  include_context "two player game"

  before { go_to_main_phase! }

  let!(:bear) { ResolvePermanent("Grizzly Bears", owner: p2) }

  def enchant!(text)
    aura_class = load_card(text)
    aura = aura_class.new(game: game, owner: p1)
    p1.hand.add(aura)
    p1.add_mana(blue: 2)
    p1.cast(card: aura) { _1.pay_mana(generic: { blue: 1 }, blue: 1).targeting(bear) }
    game.stack.resolve!
    game.settle!
    bear
  end

  it "sets base power and toughness and removes abilities" do
    enchant!(<<~TEXT)
      Test Shrinker {1}{U}
      Enchantment — Aura
      Enchant creature
      Enchanted creature loses all abilities and has base power and toughness 1/1.
    TEXT

    expect([bear.power, bear.toughness]).to eq([1, 1])
  end

  it "also sets a colour and creature type" do
    enchant!(<<~TEXT)
      Test Elkifier {1}{U}
      Enchantment — Aura
      Enchant creature
      Enchanted creature loses all abilities and is a green Elk creature with base power and toughness 3/3.
    TEXT

    expect([bear.power, bear.toughness]).to eq([3, 3])
    expect(bear.colors).to eq([:green])
    expect(bear.type?("Elk")).to eq(true)
  end

  it "makes the creature a colorless subtype of the same card types" do
    text = <<~TEXT
      Test Noggler {1}{U}
      Enchantment — Aura
      Enchant creature
      Enchanted creature loses all abilities and is a colorless Noggle with base power and toughness 1/1.
    TEXT
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    enchant!(text)

    expect([bear.power, bear.toughness]).to eq([1, 1])
    expect(bear.colors).to be_empty
    expect(bear.type?("Noggle")).to eq(true)
    expect(bear.type?("Creature")).to eq(true)
  end
end
