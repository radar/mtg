# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Whenever you attack, you may pay {E}{E}{E}. When you do, put two +1/+1 counters and a flying counter on target attacking creature. It becomes an Angel in addition to its other types." do
  include_context "two player game"

  let(:text) do
    "Parsed Guide {2}{W}\nCreature — Spirit\n" \
      "Whenever you attack, you may pay {E}{E}{E}. When you do, put two +1/+1 counters and a flying counter on target attacking creature. " \
      "It becomes an Angel in addition to its other types.\n1/1\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedGuide)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:guide) { ResolvePermanent("Parsed Guide", owner: p1) }
  let!(:bear) { ResolvePermanent("Grizzly Bears", owner: p1) }

  def attack
    skip_to_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker: bear, target: p2)
    current_turn.attackers_declared!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "pays energy, buffs the attacker and makes it an Angel" do
    p1.add_counter("energy", amount: 3)
    attack
    game.resolve_choice!
    game.settle!

    expect(p1.energy).to eq(0)
    expect(bear.power).to eq(4)
    expect(bear.type?("Angel")).to be(true)
  end

  it "does nothing without enough energy" do
    p1.add_counter("energy", amount: 2)
    attack
    expect(game.choices).to be_empty
    expect(bear.type?("Angel")).to be(false)
  end
end
