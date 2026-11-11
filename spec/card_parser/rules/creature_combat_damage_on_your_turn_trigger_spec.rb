# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Whenever a creature you control deals combat damage during your turn, put that many +1/+1 counters on it." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Quilled Wurm {4}{G}{G}\nCreature — Wurm\nTrample\n" \
      "Whenever a creature you control deals combat damage during your turn, put that many +1/+1 counters on it.\n7/7\n"
  end

  before { load_card(text) }

  let!(:wurm) { ResolvePermanent("Parsed Quilled Wurm", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }

  def counters_on(permanent) = permanent.counters.of_type(Magic::Counters::Plus1Plus1).count

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "puts counters equal to the damage on the creature that dealt it during your turn" do
    skip_to_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker: bears, target: p2)
    current_turn.attackers_declared!
    go_to_combat_damage!
    game.settle!

    expect(p2.life).to eq(18)
    expect(counters_on(bears)).to eq(2)
    expect(counters_on(wurm)).to eq(0)
  end

  it "does nothing during an opponent's turn" do
    attacker = ResolvePermanent("Grizzly Bears", owner: p2)
    go_to_main_phase_for!(p2)
    current_turn.beginning_of_combat!
    current_turn.declare_attackers!
    p2.declare_attacker(attacker:, target: p1)
    current_turn.attackers_declared!
    current_turn.declare_blocker(wurm, attacker:)
    go_to_combat_damage!
    game.settle!

    expect(attacker.card.zone).to be_graveyard
    expect(counters_on(wurm)).to eq(0)
  end
end
