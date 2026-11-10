# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'All creatures have haste.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Hastener {2}{R}\nCreature — Elemental\nAll creatures have haste.\n1/1\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:hastener) { ResolvePermanent("Parsed Hastener", owner: p1) }

  it "gives haste to every creature, including opponents'" do
    mine = ResolvePermanent("Grizzly Bears", owner: p1)
    theirs = ResolvePermanent("Grizzly Bears", owner: p2)
    game.tick!

    expect(mine).to be_haste
    expect(theirs).to be_haste
    expect(hastener).to be_haste
  end

  it "stops when the source leaves" do
    mine = ResolvePermanent("Grizzly Bears", owner: p1)
    hastener.destroy!
    game.settle!

    expect(mine).not_to be_haste
  end
end
