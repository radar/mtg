# frozen_string_literal: true

require "spec_helper"

RSpec.describe "where X is half the number of artifacts you control, rounded down" do
  include_context "two player game"

  before do
    unless Magic::Cards.const_defined?(:ParsedHalver)
      source = Magic::CardGenerator.generate(
        Magic::CardParser.parse("Parsed Halver {2}{R}\nCreature — Giant\nWhen ~ enters, you draw X cards and you lose X life, where X is half the number of artifacts you control, rounded down.\n3/3\n")
      )
      TOPLEVEL_BINDING.eval(source)
    end
    go_to_main_phase!
    3.times { ResolvePermanent("Sol Ring", owner: p1) }
  end

  it "draws and loses half the artifacts, rounded down" do
    hand = p1.hand.count
    ResolvePermanent("Parsed Halver", owner: p1)
    game.settle!

    expect(p1.hand.count).to eq(hand + 1)
    expect(p1.life).to eq(19)
  end

  it "rounds up when asked" do
    expect(Magic::CardParser::Count.parse("half the number of artifacts you control, rounded up")).to include("+ 1) / 2")
  end
end
