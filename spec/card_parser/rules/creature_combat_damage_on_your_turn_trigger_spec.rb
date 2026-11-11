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

  def attack_with(attacker)
    skip_to_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker:, target: p2)
    current_turn.attackers_declared!
  end

  it "triggers once with the total when a trampler splits its damage between a blocker and the player" do
    dreadmaw = ResolvePermanent("Colossal Dreadmaw", owner: p1)
    blocker = ResolvePermanent("Grizzly Bears", owner: p2)
    attack_with(dreadmaw)
    current_turn.declare_blocker(blocker, attacker: dreadmaw)
    expect_any_instance_of(Magic::Cards::ParsedQuilledWurm::CreatureCombatDamageOnYourTurnTrigger).to receive(:call).once.and_call_original
    go_to_combat_damage!
    game.settle!

    expect(blocker.card.zone).to be_graveyard
    expect(p2.life).to eq(16)
    expect(counters_on(dreadmaw)).to eq(6)
  end

  it "triggers once per damage step for double strike" do
    vindicator = ResolvePermanent("Swiftblade Vindicator", owner: p1)
    attack_with(vindicator)
    go_to_combat_damage!
    game.settle!

    steps = current_turn.events.grep(Magic::Events::CombatDamageStepDealt).select { _1.source == vindicator }
    expect(steps.map(&:damage)).to eq([1, 2])
    # 1 first-strike damage -> one counter, then 2 regular damage from the 2/2 -> two more.
    expect(counters_on(vindicator)).to eq(3)
    expect(p2.life).to eq(17)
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
