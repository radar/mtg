# frozen_string_literal: true

require "spec_helper"

RSpec.describe "pain mana abilities and 'player or planeswalker' combat damage" do
  it "writes a mana ability that damages its controller" do
    source = Magic::CardGenerator.generate(Magic::CardParser.parse("Test Ring\nLand\n{T}: Add {R}. ~ deals 1 damage to you.\n"))
    expect(source).to include("add_mana(red: 1)", "deal_damage 1, to: source.controller")
  end

  it "triggers on combat damage to a planeswalker too" do
    source = Magic::CardGenerator.generate(
      Magic::CardParser.parse("Test Frog {1}{U}\nCreature — Frog\nWhenever ~ deals combat damage to a player or planeswalker, draw a card.\n1/2\n")
    )
    expect(source).to include("event.target.planeswalker?")
  end
end
