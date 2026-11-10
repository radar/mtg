# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'Other Giants you control have double strike.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Giant Lord {3}{R}\nCreature — Giant\nOther Giants you control have double strike.\n2/2\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:lord) { ResolvePermanent("Parsed Giant Lord", owner: p1) }

  it "gives double strike to other Giants you control only" do
    giant = ResolvePermanent("Axegrinder Giant", owner: p1)
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    theirs = ResolvePermanent("Axegrinder Giant", owner: p2)
    game.tick!

    expect(giant).to be_double_strike
    expect(bears).not_to be_double_strike
    expect(theirs).not_to be_double_strike
    expect(lord).not_to be_double_strike
  end
end
