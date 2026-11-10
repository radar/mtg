# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'Other tapped creatures you control have indestructible.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Watershaper {2}{U}\nCreature — Merfolk\nOther tapped creatures you control have indestructible.\n2/2\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:watershaper) { ResolvePermanent("Parsed Watershaper", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }

  it "gives a tapped creature indestructible" do
    bears.tap!
    game.tick!
    expect(bears).to be_indestructible
  end

  it "does not give an untapped creature indestructible" do
    expect(bears).not_to be_indestructible
  end

  it "does not give itself indestructible when tapped" do
    watershaper.tap!
    game.tick!
    expect(watershaper).not_to be_indestructible
  end

  it "does not affect an opponent's tapped creature" do
    theirs = ResolvePermanent("Grizzly Bears", owner: p2)
    theirs.tap!
    game.tick!
    expect(theirs).not_to be_indestructible
  end
end
