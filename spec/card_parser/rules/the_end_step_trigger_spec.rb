# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "At the beginning of the end step, sacrifice ~." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Ball Lightning {R}{R}{R}\nCreature — Elemental\nTrample\nHaste\n" \
      "At the beginning of the end step, sacrifice this creature.\n6/1\n"
  end

  before { load_card(text) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "is sacrificed at the end step" do
    go_to_main_phase!
    ball = ResolvePermanent("Parsed Ball Lightning", owner: p1)
    current_turn.end!
    game.settle!
    expect(ball.card.zone).to be_graveyard
  end

  it "is sacrificed at the opponent's end step too" do
    go_to_main_phase_for!(p2)
    ball = ResolvePermanent("Parsed Ball Lightning", owner: p1)
    current_turn.end!
    game.settle!
    expect(ball.card.zone).to be_graveyard
  end
end
