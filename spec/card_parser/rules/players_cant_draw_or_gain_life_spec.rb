# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Rules::PlayersCantDrawOrGainLife do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Aria {1}{B}\nEnchantment\nPlayers can't draw cards or gain life.\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  it "stops every player drawing and gaining life, until it leaves" do
    aria = ResolvePermanent("Parsed Aria", owner: p1)
    hand = [p1, p2].map { _1.hand.count }
    [p1, p2].each(&:draw!)
    p2.gain_life(3)

    expect([p1, p2].map { _1.hand.count }).to eq(hand)
    expect(p2.life).to eq(20)

    aria.destroy!
    game.settle!
    p2.draw!
    p2.gain_life(3)

    expect(p2.hand.count).to eq(hand.last + 1)
    expect(p2.life).to eq(23)
  end
end
