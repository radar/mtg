# frozen_string_literal: true

require "spec_helper"

RSpec.describe "generated Vehicles" do
  let(:text) { "Generated Test Wagon {3}\nArtifact — Vehicle\nCrew 2\n4/4\n" }
  let(:source) { Magic::CardGenerator.generate(Magic::CardParser.parse(text)) }

  it "builds a Vehicle with its crew number and printed power and toughness" do
    expect(source).to include('Vehicle("Generated Test Wagon")', "crew 2", "power 4", "toughness 4")
  end

  it "evals to a Vehicle subclass" do
    TOPLEVEL_BINDING.eval(source, "(generated vehicle spec)")

    klass = Magic::Cards::GeneratedTestWagon
    expect(klass.ancestors).to include(Magic::Cards::Vehicle)
    expect(klass::CREW).to eq(2)
    expect([klass::POWER, klass::TOUGHNESS]).to eq([4, 4])
  end
end
