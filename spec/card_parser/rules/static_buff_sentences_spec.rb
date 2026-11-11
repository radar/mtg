# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Rules::StaticBuffSentences do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Elenda {2}{W}{B}\nLegendary Creature — Vampire Knight\nLifelink, hexproof from instants\n" \
      "As long as your life total is greater than your starting life total, ~ gets +1/+1 and has menace. " \
      "~ gets an additional +5/+5 as long as your life total is at least 10 greater than your starting life total.\n4/4\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
  end

  let!(:elenda) { ResolvePermanent("Parsed Elenda", owner: p1) }

  def life_to(total)
    p1.gain_life(total - p1.life)
    game.settle!
    game.tick!
  end

  it "is a plain 4/4 at the starting life total" do
    game.tick!
    expect([elenda.power, elenda.toughness]).to eq([4, 4])
    expect(elenda).not_to have_keyword(Magic::Keywords::MENACE)
  end

  it "gets +1/+1 and menace above the starting life total" do
    life_to(21)
    expect([elenda.power, elenda.toughness]).to eq([5, 5])
    expect(elenda).to have_keyword(Magic::Keywords::MENACE)
  end

  it "stays 5/5 at nine above" do
    life_to(29)
    expect(elenda.power).to eq(5)
  end

  it "gets an additional +5/+5 at least ten above" do
    life_to(30)
    expect([elenda.power, elenda.toughness]).to eq([10, 10])
    expect(elenda).to have_keyword(Magic::Keywords::MENACE)
  end

  it "ignores lines that aren't all buffs" do
    expect(described_class.parse("~ gets +1/+1. Draw a card.")).to be_nil
  end
end
