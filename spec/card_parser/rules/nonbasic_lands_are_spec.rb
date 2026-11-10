# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Nonbasic lands are Islands.\"" do
  include_context "two player game"

  let(:text) { "Parsed Moon Lord {1}{U}{U}\nCreature — Merfolk Wizard\nNonbasic lands are Islands.\n2/2\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedMoonLord)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "makes nonbasic lands Islands but not basics" do
    ResolvePermanent("Parsed Moon Lord", owner: p1)
    cave = ResolvePermanent("Urzas Cave", owner: p2)
    forest = ResolvePermanent("Forest", owner: p2)
    game.tick!

    expect(cave.type?("Island")).to eq(true)
    expect(forest.type?("Island")).to eq(false)
  end
end
