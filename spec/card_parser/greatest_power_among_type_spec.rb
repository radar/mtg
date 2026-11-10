# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "Parsed 'you gain X life, where X is the greatest power among Giants you control.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Pummeler {3}{R}\nCreature — Giant\nWhen ~ enters, you gain X life, where X is the greatest power among Giants you control.\n4/4\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  it "counts only Giants, including itself" do
    ResolvePermanent("Axegrinder Giant", owner: p1)
    ResolvePermanent("Grizzly Bears", owner: p1)
    ResolvePermanent("Parsed Pummeler", owner: p1)
    game.settle!

    expect(p1.life).to eq(26)
  end

  it "ignores an opponent's Giants" do
    ResolvePermanent("Axegrinder Giant", owner: p2)
    ResolvePermanent("Parsed Pummeler", owner: p1)
    game.settle!

    expect(p1.life).to eq(24)
  end
end
