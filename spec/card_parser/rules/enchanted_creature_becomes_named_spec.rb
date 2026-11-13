# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "\"Enchanted creature loses all abilities and is a green and white Citizen creature ... named Legitimate Businessperson.\"" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Witness Protection {U}\nEnchantment — Aura\nEnchant creature\n" \
      "Enchanted creature loses all abilities and is a green and white Citizen creature with base power and toughness 1/1 " \
      "named Legitimate Businessperson. (It loses all other colors, card types, creature types, and names.)\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:angel) { ResolvePermanent("Serra Angel", owner: p2) }

  def enchant!(target)
    card = Card("Parsed Witness Protection", owner: p1).tap { p1.hand.add(_1) }
    p1.add_mana(blue: 1)
    p1.cast(card:) { _1.pay_mana(blue: 1).targeting(target) }
    game.stack.resolve!
    game.tick!
    p1.permanents.find { _1.name == "Parsed Witness Protection" }
  end

  it "turns the creature into a vanilla green and white 1/1 Citizen named Legitimate Businessperson, until the Aura leaves" do
    aura = enchant!(angel)

    expect(angel.name).to eq("Legitimate Businessperson")
    expect(angel.colors).to contain_exactly(:green, :white)
    expect(angel.type?("Citizen")).to be(true)
    expect(angel.type?("Angel")).to be(false)
    expect([angel.power, angel.toughness]).to eq([1, 1])
    expect(angel.flying?).to be(false)

    aura.destroy!
    game.settle!

    expect(angel.name).to eq("Serra Angel")
    expect(angel.flying?).to be(true)
    expect([angel.power, angel.toughness]).to eq([4, 4])
  end
end
