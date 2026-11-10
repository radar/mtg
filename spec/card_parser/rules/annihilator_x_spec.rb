# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Annihilator X, where X is the number of +1/+1 counters on it" do
  include_context "two player game"

  let(:text) do
    "Parsed Counter Eldrazi {5}\nCreature — Eldrazi\n~ has annihilator X, where X is the number of +1/+1 counters on it.\n2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedCounterEldrazi)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  def attack(creature)
    skip_to_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker: creature, target: p2)
    current_turn.attackers_declared!
    game.settle!
    game.tick!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "makes the defending player sacrifice as many permanents as it has +1/+1 counters" do
    eldrazi = ResolvePermanent("Parsed Counter Eldrazi")
    eldrazi.add_counter(Magic::Counters::Plus1Plus1, amount: 2)
    4.times { ResolvePermanent("Grizzly Bears", owner: p2) }

    attack(eldrazi)
    game.skip_choice!
    game.settle!

    expect(p2.permanents.size).to eq(2)
  end

  it "does nothing without counters" do
    eldrazi = ResolvePermanent("Parsed Counter Eldrazi")
    2.times { ResolvePermanent("Grizzly Bears", owner: p2) }

    attack(eldrazi)

    expect(game.choices).to be_empty
    expect(p2.permanents.size).to eq(2)
  end
end
