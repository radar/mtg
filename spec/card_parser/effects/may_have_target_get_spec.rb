# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "At the beginning of combat on your turn, you may have target creature get +2/+0 until end of turn." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Rattle Shaman {3}{R}\nCreature — Goblin Shaman\n" \
      "At the beginning of combat on your turn, you may have target creature get +2/+0 until end of turn.\n2/2\n"
  end

  before { load_card(text) }

  let!(:shaman) { ResolvePermanent("Parsed Rattle Shaman", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }

  before do
    go_to_main_phase!
    current_turn.beginning_of_combat!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "gives the chosen creature +2/+0 when accepted" do
    game.resolve_choice!(target: bears)
    game.resolve_choice!
    expect(bears.power).to eq(4)
    expect(shaman.power).to eq(2)
  end

  it "does nothing when declined" do
    game.resolve_choice!(target: bears)
    game.skip_choice!
    expect(game.choices).to be_empty
    expect(bears.power).to eq(2)
    expect(shaman.power).to eq(2)
  end
end
