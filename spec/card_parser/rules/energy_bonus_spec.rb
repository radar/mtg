# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"If you would get one or more {E}, you get that many plus one {E} instead.\"" do
  include_context "two player game"

  let(:text) { "Parsed Energizer {1}{U}\nArtifact\nIf you would get one or more {E}, you get that many plus one {E} instead.\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedEnergizer)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "gives you one extra energy" do
    ResolvePermanent("Parsed Energizer", owner: p1)
    ResolvePermanent("Tempest Harvester", owner: p1)

    expect(p1.energy).to eq(3)
  end

  it "does not affect an opponent" do
    ResolvePermanent("Parsed Energizer", owner: p1)
    ResolvePermanent("Tempest Harvester", owner: p2)

    expect(p2.energy).to eq(2)
  end
end
