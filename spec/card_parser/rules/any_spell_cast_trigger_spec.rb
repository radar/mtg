# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Whenever you cast a spell, put a +1/+1 counter on ~ for each of that spell's colors." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Ramos {6}\nLegendary Artifact Creature — Dragon\nFlying\n" \
      "Whenever you cast a spell, put a +1/+1 counter on Parsed Ramos for each of that spell's colors.\n" \
      "Remove five +1/+1 counters from Parsed Ramos: Add {W}{W}{U}{U}{B}{B}{R}{R}{G}{G}. Activate only once each turn.\n4/4\n"
  end

  before do
    load_card(text)
    go_to_main_phase!
  end

  let!(:ramos) { ResolvePermanent("Parsed Ramos", owner: p1) }

  def counters = ramos.counters.of_type(Magic::Counters::Plus1Plus1).count

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "is a legendary artifact creature" do
    expect(ramos.legendary?).to be(true)
    expect(ramos.artifact?).to be(true)
    expect(ramos.type?("Dragon")).to be(true)
  end

  it "puts a counter for each color of a spell you cast" do
    p1.add_mana(black: 2, green: 1)
    p1.cast(card: Card("Nyx Weaver", owner: p1)) { _1.pay_mana(generic: { black: 1 }, black: 1, green: 1) }
    game.settle!
    expect(counters).to eq(2)
  end

  it "puts no counters for a colorless spell" do
    p1.add_mana(colorless: 1)
    p1.cast(card: Card("Sol Ring", owner: p1)) { _1.pay_mana(generic: { colorless: 1 }) }
    game.settle!
    expect(counters).to eq(0)
  end

  it "ignores an opponent's spell" do
    p2.add_mana(red: 1)
    p2.cast(card: Card("Lightning Bolt", owner: p2)) { _1.pay_mana(red: 1); _1.targeting(p1) }
    game.settle!
    expect(counters).to eq(0)
  end
end
