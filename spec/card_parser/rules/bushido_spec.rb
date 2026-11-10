# frozen_string_literal: true

require "spec_helper"

RSpec.describe "bushido keyword" do
  include_context "two player game"

  before do
    unless Magic::Cards.const_defined?(:ParsedBushidoSamurai)
      text = "Parsed Bushido Samurai {1}{W}\nCreature — Human Samurai\nBushido 2\n2/2\n"
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  def attack_with(attacker)
    skip_to_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker:, target: p2)
    current_turn.attackers_declared!
  end

  it "parses" do
    rule = Magic::CardParser::Rules::Keywords.parse("Bushido 2")
    expect(rule.keywords).to eq(["Keywords::Bushido.new(2)"])
  end

  it "gets +N/+N when it becomes blocked" do
    samurai = ResolvePermanent("Parsed Bushido Samurai", owner: p1)
    blockers = [ResolvePermanent("Grizzly Bears", owner: p2), ResolvePermanent("Grizzly Bears", owner: p2)]
    attack_with(samurai)
    blockers.each { current_turn.declare_blocker(_1, attacker: samurai) }
    game.settle!

    expect([samurai.power, samurai.toughness]).to eq([4, 4])
  end

  it "gets +N/+N when it blocks" do
    samurai = ResolvePermanent("Parsed Bushido Samurai", owner: p2)
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    attack_with(bears)
    current_turn.declare_blocker(samurai, attacker: bears)
    game.settle!

    expect([samurai.power, samurai.toughness]).to eq([4, 4])
  end

  it "does nothing when unblocked" do
    samurai = ResolvePermanent("Parsed Bushido Samurai", owner: p1)
    attack_with(samurai)
    game.settle!

    expect([samurai.power, samurai.toughness]).to eq([2, 2])
  end
end
