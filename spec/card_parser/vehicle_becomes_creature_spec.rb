# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Effects::VehicleBecomesCreature do
  it "parses the Vehicle animation line" do
    expect(described_class.parse("This Vehicle becomes an artifact creature until end of turn.")).to eq(described_class.new)
  end

  it "ignores a line with printed power and toughness" do
    expect(described_class.parse("~ becomes a 4/4 artifact creature until end of turn.")).to be_nil
  end

  it "adds the Creature type to the permanent" do
    source = described_class.new.resolve_call
    expect(source).to include("add_types(T::Creature)")
  end

  describe "on a generated Vehicle" do
    include_context "two player game"

    before do
      unless Magic::Cards.const_defined?(:ParsedEnergyWagon)
        text = "Parsed Energy Wagon {3}\nArtifact — Vehicle\n" \
               "Pay {E}{E}: This Vehicle becomes an artifact creature until end of turn.\nCrew 1\n3/3\n"
        TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
      end
      go_to_main_phase!
    end

    it "keeps Crew alongside the new ability" do
      wagon = ResolvePermanent("Parsed Energy Wagon", owner: p1)
      expect(wagon.activated_abilities.size).to eq(2)
    end
  end
end
