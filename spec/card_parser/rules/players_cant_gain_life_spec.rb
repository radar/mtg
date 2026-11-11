# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Rules::PlayersCantDrawOrGainLife, "players can't gain life" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Cindermaw {2}{R}\nCreature — Dinosaur Beast\nTrample\nPlayers can't gain life.\n4/3\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  it "stops every player gaining life (but not drawing), until it leaves" do
    cindermaw = ResolvePermanent("Parsed Cindermaw", owner: p1)
    hand = p2.hand.count
    p1.gain_life(3)
    p2.gain_life(3)
    p2.draw!

    expect([p1.life, p2.life]).to eq([20, 20])
    expect(p2.hand.count).to eq(hand + 1)

    cindermaw.destroy!
    game.settle!
    p2.gain_life(3)

    expect(p2.life).to eq(23)
  end
end
