# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "For each land you control, create a Treasure token." do
  include_context "two player game"
  include CardParserHelpers

  let(:text) { "Parsed Bounty {6}{R}\nSorcery\nFor each land you control, create a Treasure token.\n" }
  let!(:card_class) { load_card(text) }

  before do
    3.times { ResolvePermanent("Mountain", owner: p1) }
    ResolvePermanent("Island", owner: p2)
    go_to_main_phase!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "creates one Treasure per land you control" do
    card = Card("Parsed Bounty", owner: p1)
    p1.hand.add(card)
    p1.add_mana(red: 7)
    p1.cast(card:) { _1.pay_mana(red: 1, generic: { red: 6 }) }
    game.stack.resolve!
    game.settle!

    expect(p1.permanents.count { _1.name == "Treasure" }).to eq(3)
    expect(p2.permanents.map(&:name)).to eq(["Island"])
  end
end
