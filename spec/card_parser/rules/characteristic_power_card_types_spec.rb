# frozen_string_literal: true

require "spec_helper"

RSpec.describe "~'s power is equal to the number of card types among cards in your graveyard and its toughness is equal to that number plus 1." do
  include_context "two player game"

  let(:text) do
    "Parsed Typegoyf {B}\nCreature — Lhurgoyf\n" \
      "~'s power is equal to the number of card types among cards in your graveyard and its toughness is equal to that number plus 1.\n" \
      "*/1+*\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedTypegoyf)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let(:goyf) { ResolvePermanent("Parsed Typegoyf", owner: p1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "is 0/1 with an empty graveyard" do
    expect([goyf.power, goyf.toughness]).to eq([0, 1])
  end

  it "grows with each distinct card type in the graveyard" do
    goyf
    p1.graveyard.add(Card("Lightning Bolt", owner: p1))
    p1.graveyard.add(Card("Island", owner: p1))
    p1.graveyard.add(Card("Island", owner: p1))
    game.tick!

    expect([goyf.power, goyf.toughness]).to eq([2, 3])
  end
end
