# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'Kithkin creatures you control also gain first strike until end of turn.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Fowlknight {W}{W}\nCreature — Kithkin Knight\nFlying, vigilance\n" \
      "When ~ enters, creatures you control get +1/+0 until end of turn. Kithkin creatures you control also gain first strike until end of turn.\n2/2\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    load_card("Parsed Kithkin {W}\nCreature — Kithkin\n1/1\n")
    go_to_main_phase!
  end

  it "pumps every creature but gives first strike only to Kithkin" do
    kithkin = ResolvePermanent("Parsed Kithkin", owner: p1)
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    theirs = ResolvePermanent("Parsed Kithkin", owner: p2)
    ResolvePermanent("Parsed Fowlknight", owner: p1)
    game.settle!
    game.stack.resolve!
    game.tick!

    expect([kithkin.power, bears.power, theirs.power]).to eq([2, 3, 1])
    expect(kithkin).to have_keyword(Magic::Cards::Keywords::FIRST_STRIKE)
    expect(bears).not_to have_keyword(Magic::Cards::Keywords::FIRST_STRIKE)
    expect(theirs).not_to have_keyword(Magic::Cards::Keywords::FIRST_STRIKE)
  end
end
