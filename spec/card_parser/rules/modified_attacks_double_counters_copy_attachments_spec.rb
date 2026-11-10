# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Whenever a modified creature you control attacks, double the number of each kind of counter on it. Then for each nontoken permanent attached to it, create a token that's a copy of that permanent attached to that creature." do
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Skycaptain {2}{W}
      Creature — Human Knight
      Whenever a modified creature you control attacks, double the number of each kind of counter on it. Then for each nontoken permanent attached to it, create a token that's a copy of that permanent attached to that creature.
      4/4
    TEXT
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedSkycaptain)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:captain) { ResolvePermanent("Parsed Skycaptain", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }

  def attack_with(creature)
    skip_to_combat!
    current_turn.declare_attackers!
    current_turn.declare_attacker(creature, target: p2)
    current_turn.attackers_declared!
    game.settle!
    game.stack.resolve!
    game.settle!
  end

  def plus_counters(creature) = creature.counters.of_type(Magic::Counters::Plus1Plus1).count

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "doubles the counters on an attacking modified creature" do
    bears.add_counter(Magic::Counters::Plus1Plus1, amount: 2)
    game.settle!
    attack_with(bears)

    expect(plus_counters(bears)).to eq(4)
  end

  it "does nothing for an unmodified attacker" do
    attack_with(bears)

    expect(plus_counters(bears)).to eq(0)
    expect(bears.attachments).to be_empty
  end

  it "copies each nontoken attached Equipment as a token" do
    gear = ResolvePermanent("Adventuring Gear", owner: p1)
    gear.attach_to!(bears)
    attack_with(bears)

    expect(bears.attachments.count).to eq(2)
    expect(bears.attachments.count(&:token?)).to eq(1)
  end
end
