# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Whenever a creature you control attacks or blocks, it gets +X/+X until end of turn, where X is the difference between its power and toughness." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Besieged Sage {2}{G}
      Creature — Treefolk
      Whenever a creature you control attacks or blocks, it gets +X/+X until end of turn, where X is the difference between its power and toughness.
      1/1
    TEXT
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
  end

  it "pumps an attacking creature by the difference between its power and toughness" do
    go_to_main_phase!
    ResolvePermanent("Parsed Besieged Sage", owner: p1)
    courser = ResolvePermanent("Courser Of Kruphix", owner: p1)
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    skip_to_combat!
    current_turn.declare_attackers!
    current_turn.declare_attacker(courser, target: p2)
    current_turn.declare_attacker(bears, target: p2)
    current_turn.attackers_declared!
    game.settle!

    expect([courser.power, courser.toughness]).to eq([4, 6])
    expect([bears.power, bears.toughness]).to eq([2, 2])
  end

  it "pumps a blocking creature you control, but not the opponent's" do
    go_to_main_phase_for!(p2)
    ResolvePermanent("Parsed Besieged Sage", owner: p1)
    courser = ResolvePermanent("Courser Of Kruphix", owner: p1)
    attacker = ResolvePermanent("Courser Of Kruphix", owner: p2)
    skip_to_combat!
    current_turn.declare_attackers!
    current_turn.declare_attacker(attacker, target: p1)
    current_turn.attackers_declared!
    current_turn.declare_blocker(courser, attacker: attacker)
    game.settle!

    expect([courser.power, courser.toughness]).to eq([4, 6])
    expect([attacker.power, attacker.toughness]).to eq([2, 4])
  end
end
