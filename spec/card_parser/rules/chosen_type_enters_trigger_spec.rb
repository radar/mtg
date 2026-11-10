# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'Whenever a permanent you control of the chosen type enters, ...'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Pennant {2}\nArtifact\nAs ~ enters, choose Elemental, Elf, Faerie, Giant, Goblin, Kithkin, Merfolk, or Treefolk.\n" \
      "Whenever a permanent you control of the chosen type enters, you gain 1 life.\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    load_card("Parsed Goblin {R}\nCreature — Goblin\n1/1\n")
    go_to_main_phase!
    ResolvePermanent("Parsed Pennant", owner: p1)
    game.settle!
    game.resolve_choice!(creature_type: "Goblin")
  end

  it "gains 1 life when a permanent of the chosen type enters under your control" do
    expect { ResolvePermanent("Parsed Goblin", owner: p1) }.to change { p1.life }.by(1)
  end

  it "ignores a permanent of another type" do
    expect { ResolvePermanent("Grizzly Bears", owner: p1) }.not_to(change { p1.life })
  end

  it "ignores a chosen-type permanent an opponent controls" do
    expect { ResolvePermanent("Parsed Goblin", owner: p2) }.not_to(change { p1.life })
  end
end
