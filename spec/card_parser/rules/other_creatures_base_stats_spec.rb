# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Other creatures have base power and toughness 2/2 and are Bears in addition to their other types.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Bear King {G}{W}\nLegendary Creature — Bear\n" \
      "Other creatures have base power and toughness 2/2 and are Bears in addition to their other types.\n2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedBearKing)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "makes other creatures 2/2 Bears, including opponents'" do
    king = ResolvePermanent("Parsed Bear King", owner: p1)
    giant = ResolvePermanent("Serra Angel", owner: p2)
    game.settle!

    expect([giant.power, giant.toughness]).to eq([2, 2])
    expect(giant.types.map(&:to_s)).to include("Bear")
    expect(king.types.map(&:to_s)).to include("Bear")
  end

  it "does not change the source's own stats" do
    king = ResolvePermanent("Parsed Bear King", owner: p1)
    big = ResolvePermanent("Serra Angel", owner: p1)
    game.settle!

    expect([king.power, king.toughness]).to eq([2, 2])
    expect([big.power, big.toughness]).to eq([2, 2])
  end
end
