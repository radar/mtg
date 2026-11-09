# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Effects::GainEnergy do
  it "counts the {E} symbols" do
    expect(Magic::CardParser::Effect.parse("You get {E}{E}{E}.").resolve_call).to eq("gain_energy 3")
    expect(Magic::CardParser::Effect.parse("You get {E}.").resolve_call).to eq("gain_energy 1")
  end

  it "ignores other lines" do
    expect(Magic::CardParser::Effect.parse("You gain 3 life.")).to be_a(Magic::CardParser::Effects::GainLife)
  end
end
