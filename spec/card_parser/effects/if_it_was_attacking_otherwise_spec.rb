# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Whenever another creature you control dies, draw a card if it was attacking. Otherwise, ~ deals 1 damage to each opponent." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Garna {1}{B}{R}{R}\nLegendary Creature — Human Berserker\n" \
      "Whenever another creature you control dies, draw a card if it was attacking. Otherwise, Parsed Garna deals 1 damage to each opponent.\n4/3\n"
  end

  before { load_card(text) }

  let!(:garna) { ResolvePermanent("Parsed Garna", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "draws a card when an attacking creature dies" do
    dreadmaw = ResolvePermanent("Colossal Dreadmaw", owner: p2)
    skip_to_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker: bears, target: p2)
    current_turn.attackers_declared!
    current_turn.declare_blocker(dreadmaw, attacker: bears)
    hand = p1.hand.count
    go_to_combat_damage!
    game.settle!

    expect(bears.card.zone).to be_graveyard
    expect(p1.hand.count).to eq(hand + 1)
    expect(p2.life).to eq(20)
  end

  it "deals 1 damage to each opponent when a creature that wasn't attacking dies" do
    go_to_main_phase!
    hand = p1.hand.count
    bears.destroy!
    game.settle!

    expect(p2.life).to eq(19)
    expect(p1.hand.count).to eq(hand)
  end
end
