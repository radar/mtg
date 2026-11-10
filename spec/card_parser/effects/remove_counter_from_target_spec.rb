# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Whenever ~ deals combat damage to a player, put a +1/+1 counter on it. When you do, you may remove a counter from another target permanent or opponent." do
  include_context "two player game"

  let(:text) do
    "Parsed Slith {1}{B}\nArtifact Creature — Phyrexian Slith\n" \
      "Whenever this creature deals combat damage to a player, put a +1/+1 counter on it. " \
      "When you do, you may remove a counter from another target permanent or opponent.\n1/1\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedSlith)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:slith) { ResolvePermanent("Parsed Slith", owner: p1) }
  let!(:bear) { ResolvePermanent("Grizzly Bears", owner: p2) }

  def hit
    skip_to_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker: slith, target: p2)
    current_turn.attackers_declared!
    go_to_combat_damage!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "grows, then removes a counter from a permanent" do
    bear.add_counter("+1/+1")
    hit
    game.resolve_choice!
    game.resolve_choice!(target: bear)
    game.settle!

    expect(slith.counters.count).to eq(1)
    expect(bear.counters.count).to eq(0)
  end

  it "removes a counter from an opponent" do
    p2.add_counter("energy", amount: 2)
    hit
    game.resolve_choice!
    game.resolve_choice!(target: p2)
    game.settle!

    expect(p2.energy).to eq(1)
  end

  it "still grows when the removal is declined" do
    bear.add_counter("+1/+1")
    hit
    game.skip_choice!
    game.settle!

    expect(slith.counters.count).to eq(1)
    expect(bear.counters.count).to eq(1)
  end
end
