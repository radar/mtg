# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Whenever you gain life for the first time each turn, surveil 1." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Vanguard Seraph {3}{W}\nCreature — Angel Warrior\nFlying\n" \
      "Whenever you gain life for the first time each turn, surveil 1.\n3/3\n"
  end

  before { load_card(text) }

  let!(:seraph) { ResolvePermanent("Parsed Vanguard Seraph", owner: p1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "surveils on the first life gain of the turn only" do
    p1.gain_life(2)
    game.settle!
    expect(game.choices.last).to be_a(Magic::Choice::Surveil)
    game.skip_choice!

    p1.gain_life(2)
    game.settle!
    expect(game.choices).to be_empty
  end

  it "also triggers during an opponent's turn" do
    game.next_turn
    p1.gain_life(1)
    game.settle!
    expect(game.choices.last).to be_a(Magic::Choice::Surveil)
  end

  it "ignores an opponent gaining life" do
    p2.gain_life(2)
    game.settle!
    expect(game.choices).to be_empty
  end
end
