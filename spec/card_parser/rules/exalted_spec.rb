# frozen_string_literal: true

require "spec_helper"

RSpec.describe "exalted keyword" do
  include_context "two player game"

  before do
    unless Magic::Cards.const_defined?(:ParsedExaltedAngel)
      text = "Parsed Exalted Angel {1}{W}\nCreature — Angel\nExalted\n1/1\n"
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:angel) { ResolvePermanent("Parsed Exalted Angel", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }

  before { game.settle! }

  def attack_with(*attackers)
    skip_to_combat!
    current_turn.declare_attackers!
    attackers.each { p1.declare_attacker(attacker: _1, target: p2) }
    current_turn.attackers_declared!
    game.tick!
    game.stack.resolve! until game.stack.empty?
    game.settle!
  end

  it "parses" do
    expect(Magic::CardParser::Rules::Keywords.parse("Exalted").keywords).to eq([:exalted])
  end

  it "gives a lone attacker +1/+1" do
    attack_with(bears)

    expect([bears.power, bears.toughness]).to eq([3, 3])
  end

  it "does nothing when two creatures attack" do
    attack_with(bears, angel)

    expect([bears.power, bears.toughness]).to eq([2, 2])
  end
end
