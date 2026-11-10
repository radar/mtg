# frozen_string_literal: true

require "spec_helper"

RSpec.describe "other modified creatures you control get +X/+X, where X is ~'s power" do
  include_context "two player game"

  before do
    unless Magic::Cards.const_defined?(:ParsedPumper)
      source = Magic::CardGenerator.generate(
        Magic::CardParser.parse("Parsed Pumper {1}{G}\nCreature — Elf\nWhenever ~ attacks, other modified creatures you control get +X/+X until end of turn, where X is ~'s power.\n3/3\n")
      )
      TOPLEVEL_BINDING.eval(source)
    end
    go_to_main_phase!
  end

  let!(:pumper) { ResolvePermanent("Parsed Pumper", owner: p1) }
  let!(:modified) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:plain) { ResolvePermanent("Grizzly Bears", owner: p1) }

  it "pumps only the other modified creatures by its power" do
    modified.add_counter(Magic::Counters::Plus1Plus1)
    skip_to_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker: pumper, target: p2)
    current_turn.attackers_declared!
    game.settle!
    game.stack.resolve!

    expect(modified.power).to eq(2 + 1 + 3)
    expect(plain.power).to eq(2)
    expect(pumper.power).to eq(3)
  end
end
