# frozen_string_literal: true

require "spec_helper"

RSpec.describe "At the beginning of combat on your turn, you may pay {E}{E}. When you do, choose one —" do
  include_context "two player game"

  let(:text) do
    "Parsed Voltangel {3}{W}{W}\nCreature — Angel\nFlying\n" \
      "At the beginning of combat on your turn, you may pay {E}{E}. When you do, choose one —\n" \
      "• This creature gains vigilance and lifelink until end of turn.\n" \
      "• Other creatures you control get +1/+1 until end of turn.\n4/4\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedVoltangel)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:angel) { ResolvePermanent("Parsed Voltangel", owner: p1) }
  let!(:bear) { ResolvePermanent("Grizzly Bears", owner: p1) }

  def begin_combat
    skip_to_combat!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "pays energy and gives the first mode" do
    p1.add_counter("energy", amount: 2)
    begin_combat
    game.resolve_choice!
    game.settle!
    game.resolve_choice!(mode: 0)
    game.settle!

    expect(p1.energy).to eq(0)
    expect(angel.keywords).to include(Magic::Cards::Keywords::VIGILANCE, Magic::Cards::Keywords::LIFELINK)
    expect(bear.power).to eq(2)
  end

  it "gives the second mode" do
    p1.add_counter("energy", amount: 2)
    begin_combat
    game.resolve_choice!
    game.settle!
    game.resolve_choice!(mode: 1)
    game.settle!

    expect(bear.power).to eq(3)
    expect(angel.power).to eq(4)
  end

  it "does nothing without enough energy" do
    p1.add_counter("energy", amount: 1)
    begin_combat
    expect(game.choices).to be_empty
  end

  it "does nothing when declined" do
    p1.add_counter("energy", amount: 2)
    begin_combat
    game.skip_choice!
    game.settle!
    expect(p1.energy).to eq(2)
    expect(game.choices).to be_empty
  end
end
