# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Creature tokens you control have evolve.\"" do
  include_context "two player game"

  let(:text) { "Parsed Evolver {1}{G}\nCreature — Eldrazi\nCreature tokens you control have evolve.\n2/2\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedEvolver)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  def spawns(player = p1) = player.creatures.select { _1.name == "Eldrazi Spawn" }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "puts a +1/+1 counter on a token when a bigger creature enters" do
    evolver = ResolvePermanent("Parsed Evolver", owner: p1)
    evolver.create_eldrazi_spawn
    game.settle!
    ResolvePermanent("Grizzly Bears", owner: p1)
    game.settle!

    expect([spawns.first.power, spawns.first.toughness]).to eq([1, 2])
  end

  it "gives nothing to an opponent's token" do
    ResolvePermanent("Parsed Evolver", owner: p1)
    helper = ResolvePermanent("Birds Of Paradise", owner: p2)
    helper.create_eldrazi_spawn
    game.settle!
    ResolvePermanent("Grizzly Bears", owner: p2)
    game.settle!

    expect([spawns(p2).first.power, spawns(p2).first.toughness]).to eq([0, 1])
  end
end
