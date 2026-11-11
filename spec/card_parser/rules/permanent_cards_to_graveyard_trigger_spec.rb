# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Whenever one or more permanent cards are put into your graveyard from anywhere while ~ has a -1/-1 counter on it, remove a -1/-1 counter from ~." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Moonlit {B}
      Creature — Elemental
      Whenever one or more permanent cards are put into your graveyard from anywhere while ~ has a -1/-1 counter on it, remove a -1/-1 counter from ~.
      7/7
    TEXT
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
  end

  let!(:moonlit) { ResolvePermanent("Parsed Moonlit", owner: p1) }

  def counters = moonlit.counters.of_type(Magic::Counters::Minus1Minus1).count

  it "removes one counter, not one per card, when several permanent cards arrive together" do
    moonlit.add_counter(Magic::Counters::Minus1Minus1, amount: 3)
    p1.library.add(Card("Grizzly Bears", owner: p1))
    p1.library.add(Card("Savannah Lions", owner: p1))
    p1.mill(2)
    game.settle!

    expect(counters).to eq(2)
  end

  it "does nothing without a -1/-1 counter" do
    p1.library.add(Card("Grizzly Bears", owner: p1))
    p1.mill(1)
    game.settle!

    expect(counters).to eq(0)
  end

  it "ignores cards that are not permanent cards" do
    moonlit.add_counter(Magic::Counters::Minus1Minus1, amount: 2)
    p1.library.add(Card("Lightning Bolt", owner: p1))
    p1.mill(1)
    game.settle!

    expect(counters).to eq(2)
  end

  it "ignores cards going to an opponent's graveyard" do
    moonlit.add_counter(Magic::Counters::Minus1Minus1, amount: 2)
    p2.library.add(Card("Grizzly Bears", owner: p2))
    p2.mill(1)
    game.settle!

    expect(counters).to eq(2)
  end
end
