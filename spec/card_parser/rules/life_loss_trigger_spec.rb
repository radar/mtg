# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Whenever an opponent loses life, you gain that much life." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Bloodthirsty Conqueror {3}{B}{B}\nCreature — Vampire Knight\nFlying, deathtouch\n" \
      "Whenever an opponent loses life, you gain that much life.\n5/5\n"
  end

  before { load_card(text) }

  let!(:conqueror) { ResolvePermanent("Parsed Bloodthirsty Conqueror", owner: p1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "gains as much life as an opponent loses" do
    p2.lose_life(3)
    game.settle!
    expect(p1.life).to eq(23)
  end

  it "counts damage dealt to an opponent" do
    p2.take_damage(2)
    game.settle!
    expect(p1.life).to eq(22)
  end

  it "ignores your own life loss" do
    p1.lose_life(3)
    game.settle!
    expect(p1.life).to eq(17)
  end
end
