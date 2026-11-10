# frozen_string_literal: true

require "spec_helper"

RSpec.describe "sacrifice costs in activated abilities" do
  def costs_for(line) = Magic::CardParser::Rules::ActivatedAbility.parse(line).costs

  it "accepts an artifact or a creature type" do
    expect(costs_for("{3}, Sacrifice an artifact: Draw a card.")).to eq("{3}, Sacrifice an artifact")
    expect(costs_for("Sacrifice an Eldrazi: Draw a card.")).to eq("Sacrifice an Eldrazi")
  end

  it "pays 'two' as two separate sacrifices" do
    expect(costs_for("Sacrifice two artifacts: Draw a card.")).to eq("Sacrifice an artifact, Sacrifice an artifact")
  end

  it "pays an artifact sacrifice with an artifact" do
    source = Magic::CardGenerator.generate(Magic::CardParser.parse("Test Altar {2}\nArtifact\n{3}, Sacrifice an artifact: Draw a card.\n"))
    expect { eval(source, TOPLEVEL_BINDING) }.not_to raise_error
  end
end
