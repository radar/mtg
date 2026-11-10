# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'As ~ enters, choose <creature types>.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Pennant {2}\nArtifact\nAs ~ enters, choose Elemental, Elf, Faerie, Giant, Goblin, Kithkin, Merfolk, or Treefolk.\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  it "stores a type from the list" do
    pennant = ResolvePermanent("Parsed Pennant", owner: p1)
    game.settle!
    game.resolve_choice!(creature_type: "Faerie")

    expect(pennant.chosen_creature_type).to eq("Faerie")
  end

  it "rejects a type outside the list" do
    ResolvePermanent("Parsed Pennant", owner: p1)
    game.settle!

    expect { game.resolve_choice!(creature_type: "Human") }.to raise_error(ArgumentError)
  end
end
