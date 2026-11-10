# frozen_string_literal: true

require "spec_helper"

RSpec.describe "You may exert ~ as it attacks. When you do, target creature gets +X/+X until end of turn, where X is the number of counters on permanents you control." do
  include_context "two player game"

  let(:text) do
    "Parsed Exerter {1}{G}\nCreature — Human Warrior\n" \
      "You may exert this creature as it attacks. When you do, target creature gets +X/+X until end of turn, " \
      "where X is the number of counters on permanents you control.\n1/1\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedExerter)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:exerter) { ResolvePermanent("Parsed Exerter", owner: p1) }
  let!(:bear) { ResolvePermanent("Grizzly Bears", owner: p1) }

  def attack
    bear.add_counter("+1/+1")
    exerter.add_counter("+1/+1")
    skip_to_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker: exerter, target: p2)
    current_turn.attackers_declared!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exerts and pumps by the counters on permanents you control" do
    attack
    game.resolve_choice!
    game.settle!
    game.resolve_choice!(target: bear)
    expect(exerter.cannot_untap_next_turn).to be(true)
    expect(bear.power).to eq(5)
  end

  it "does nothing when declined" do
    attack
    game.skip_choice!
    expect(exerter.cannot_untap_next_turn).to be_falsey
    expect(bear.power).to eq(3)
  end
end
