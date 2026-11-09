# frozen_string_literal: true

require "spec_helper"

RSpec.describe "static buffs with 'where X is'" do
  def source_for(line)
    Magic::CardGenerator.generate(Magic::CardParser.parse("Test Ram {2}\nArtifact — Equipment\n#{line}\nEquip {1}\n"))
  end

  it "uses the count for X and keeps the fixed stat" do
    source = source_for("Equipped creature gets +X/+1, where X is the number of artifacts you control.")
    expect(source).to include("def power_modification = ")
    expect(source).to include("def toughness_modification = 1")
  end
end
