# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Hexproof from activated and triggered abilities\"" do
  include_context "two player game"

  let(:text) { "Parsed Warded Drake {1}{U}\nCreature — Drake\nFlying, hexproof from activated and triggered abilities\n3/2\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedWardedDrake)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let!(:drake) { ResolvePermanent("Parsed Warded Drake", owner: p2) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "keeps flying" do
    expect(drake.flying?).to be(true)
  end

  it "can't be targeted by an opponent's ability" do
    source = ResolvePermanent("Grizzly Bears", owner: p1)

    expect(drake.can_be_targeted_by?(source, controller: p1)).to be(false)
  end

  it "can be targeted by an opponent's spell" do
    expect(drake.can_be_targeted_by?(Card("Shock", owner: p1), controller: p1)).to be(true)
  end
end
