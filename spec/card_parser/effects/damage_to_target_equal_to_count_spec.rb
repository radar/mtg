# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "When ~ enters, it deals damage to target creature an opponent controls equal to the number of Goblins you control." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Volley Veteran {3}{R}\nCreature — Goblin Warrior\n" \
      "When this creature enters, it deals damage to target creature an opponent controls equal to the number of Goblins you control.\n4/2\n"
  end

  before { load_card(text) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "deals damage equal to the number of Goblins you control, counting itself" do
    ResolvePermanent("Raging Goblin", owner: p1)
    dreadmaw = ResolvePermanent("Colossal Dreadmaw", owner: p2)
    ResolvePermanent("Grizzly Bears", owner: p1)
    ResolvePermanent("Parsed Volley Veteran", owner: p1)

    expect(dreadmaw.damage).to eq(2)
  end
end
