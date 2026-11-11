# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Put a +1/+1 counter on each creature you control. Those creatures gain vigilance until end of turn." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Felidar {3}{W}\nEnchantment\nLandfall — Whenever a land you control enters, choose one —\n" \
      "• Create a 2/2 white Cat Beast creature token.\n" \
      "• Put a +1/+1 counter on each creature you control. Those creatures gain vigilance until end of turn.\n"
  end

  before do
    load_card(text)
    ResolvePermanent("Parsed Felidar", owner: p1)
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "puts a counter on each of your creatures and gives them vigilance until end of turn" do
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    theirs = ResolvePermanent("Grizzly Bears", owner: p2)
    ResolvePermanent("Forest", owner: p1)
    game.resolve_choice!(mode: 1)

    vigilance = Magic::Cards::Keywords::VIGILANCE
    expect(bears.power).to eq(3)
    expect(bears.keywords).to include(vigilance)
    expect(theirs.power).to eq(2)
    expect(theirs.keywords).not_to include(vigilance)

    current_turn.end!
    current_turn.cleanup!
    expect(bears.keywords).not_to include(vigilance)
    expect(bears.power).to eq(3)
  end

  it "creates a Cat Beast with the first mode" do
    ResolvePermanent("Forest", owner: p1)
    game.resolve_choice!(mode: 0)
    expect(p1.creatures.map(&:name)).to eq(["Cat Beast"])
  end
end
