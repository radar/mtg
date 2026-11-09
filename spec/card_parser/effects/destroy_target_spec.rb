# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Effects::DestroyTarget do
  it "targets creatures and planeswalkers" do
    effect = described_class.parse("Destroy target creature or planeswalker.")
    expect(effect.targets).to eq("(battlefield.creatures + battlefield.planeswalkers)")
  end

  it "targets planeswalkers" do
    expect(described_class.parse("Destroy target planeswalker.").targets).to eq("battlefield.planeswalkers")
  end
end
