# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "\"~ gets +1/+0 for each basic Island you control.\" (Tempest Djinn)" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Djinn {U}{U}{U}\nCreature — Djinn\nFlying\n~ gets +1/+0 for each basic Island you control.\n0/4\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:djinn) { ResolvePermanent("Parsed Djinn", owner: p1) }

  it "counts only your basic Islands" do
    2.times { ResolvePermanent("Island", owner: p1) }
    ResolvePermanent("Swamp", owner: p1)
    ResolvePermanent("Island", owner: p2)
    game.tick!

    expect([djinn.power, djinn.toughness]).to eq([2, 4])
  end

  it "is 0/4 without Islands" do
    game.tick!
    expect(djinn.power).to eq(0)
  end
end
