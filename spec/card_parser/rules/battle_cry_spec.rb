# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Battle cry and \"~ gains battle cry until end of turn\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Battle Crier {1}{R}\nCreature — Human\nBattle cry\n" \
      "Landfall — Whenever a land you control enters, ~ gains battle cry until end of turn.\n2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedBattleCrier)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "pumps each other attacking creature by +1/+0" do
    crier = ResolvePermanent("Parsed Battle Crier", owner: p1)
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    skip_to_combat!
    current_turn.declare_attackers!
    [crier, bears].each { p1.declare_attacker(attacker: _1, target: p2) }
    current_turn.attackers_declared!
    game.settle!
    game.stack.resolve! until game.stack.empty?

    expect(bears.power).to eq(3)
    expect(crier.power).to eq(2)
  end
end
