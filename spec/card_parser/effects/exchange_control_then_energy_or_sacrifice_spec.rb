# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Exchange control of ~ and target creature an opponent controls. If you do, you get {E}{E}{E}{E}, then sacrifice that creature unless you pay an amount of {E} equal to its mana value." do
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Stormdrake {1}{U}
      Creature — Drake
      When ~ enters, exchange control of ~ and target creature an opponent controls. If you do, you get {E}{E}{E}{E}, then sacrifice that creature unless you pay an amount of {E} equal to its mana value.
      3/2
    TEXT
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedStormdrake)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }
  let!(:angel) { ResolvePermanent("Serra Angel", owner: p2) }

  def enter_drake(target)
    drake = ResolvePermanent("Parsed Stormdrake", owner: p1)
    game.settle!
    game.resolve_choice!(target:) if game.choices.any?
    game.stack.resolve!
    game.settle!
    drake
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "swaps control, gives four energy, and lets the controller pay to keep the creature" do
    drake = enter_drake(bears)
    game.resolve_choice! if game.choices.any?

    expect(drake.controller).to eq(p2)
    expect(bears.controller).to eq(p1)
    expect(p1.energy).to eq(2)
    expect(p1.creatures).to include(bears)
  end

  it "sacrifices the creature when declined" do
    enter_drake(bears)
    game.skip_choice! if game.choices.any?

    expect(p1.energy).to eq(4)
    expect(p2.graveyard.cards.map(&:name)).to include("Grizzly Bears")
  end

  it "sacrifices the creature at once when the energy is short" do
    enter_drake(angel)

    expect(game.choices).to be_empty
    expect(p1.energy).to eq(4)
    expect(p2.graveyard.cards.map(&:name)).to include("Serra Angel")
  end
end
