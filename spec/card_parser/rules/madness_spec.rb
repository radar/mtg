# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Madness" do
  include_context "two player game"

  let(:text) { "Parsed Madcap {1}{R}\nCreature — Goblin\nMadness—Pay six {C}.\n2/2\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedMadcap)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let(:card) { Card("Parsed Madcap", owner: p1).tap { p1.hand.add(_1) } }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "reads a mana-symbol cost" do
    expect(Magic::CardParser::Rules::Madness.parse("Madness {1}{R}").cost).to eq(generic: 1, red: 1)
  end

  it "reads \"Pay six {C}\" as six colorless" do
    expect(card.madness_cost).to eq(colorless: 6)
  end

  it "casts the discarded card for its madness cost" do
    p1.add_mana(colorless: 6)
    card.discard!
    expect(card.zone).to be_exile

    game.resolve_choice!
    game.stack.resolve!

    expect(p1.creatures.map(&:name)).to include("Parsed Madcap")
  end

  it "puts the card into the graveyard when declined" do
    card.discard!
    game.skip_choice!

    expect(p1.graveyard.cards).to include(card)
  end
end
