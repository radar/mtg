# frozen_string_literal: true

require "spec_helper"

RSpec.describe "It deals 3 damage divided as you choose among one, two, or three targets." do
  include_context "two player game"

  let(:text) do
    "Parsed Divided Mob {3}{R}\nCreature — Goblin\nSacrifice ~: It deals 3 damage divided as you choose among one, two, or three targets.\n3/3\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedDividedMob)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:mob) { ResolvePermanent("Parsed Divided Mob", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }

  def activate(*targets, distribution: nil)
    p1.activate_ability(ability: mob.activated_abilities.first) { _1.targeting(*targets, distribution:) }
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "sacrifices itself as a cost" do
    activate(p2)
    expect(p1.graveyard.cards.map(&:name)).to eq(["Parsed Divided Mob"])
  end

  it "divides the damage among targets chosen on activation" do
    expect { activate(bears, p2, distribution: { bears => 2, p2 => 1 }) }.to change { p2.life }.by(-1)
    expect(p2.graveyard.cards.map(&:name)).to include("Grizzly Bears")
  end

  it "puts all the damage on a single target by default" do
    expect { activate(p2) }.to change { p2.life }.by(-3)
  end

  it "rejects a division that is not 3 damage" do
    expect { activate(p2, bears, distribution: { p2 => 1, bears => 1 }) }.to raise_error(/must divide 3/)
  end
end
