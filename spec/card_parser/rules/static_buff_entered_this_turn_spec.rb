# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Creatures you control get +X/+X, where X is the number of creatures that entered the battlefield under your control this turn.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Binding {2}{G}\nEnchantment\nCreatures you control get +X/+X, where X is the number of creatures that entered the battlefield under your control this turn.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedBinding)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "pumps by the creatures that entered under your control this turn" do
    ResolvePermanent("Parsed Binding", owner: p1)
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    ResolvePermanent("Grizzly Bears", owner: p1)
    ResolvePermanent("Grizzly Bears", owner: p2)
    game.tick!

    expect(bears.power).to eq(4)
    expect(bears.toughness).to eq(4)
  end

  it "stops counting creatures that entered on an earlier turn" do
    ResolvePermanent("Parsed Binding", owner: p1)
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    game.next_turn
    game.tick!

    expect(bears.power).to eq(2)
  end
end
