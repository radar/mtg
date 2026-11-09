# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Fabricate" do
  let(:source) do
    Magic::CardGenerator.generate(Magic::CardParser.parse("Test Fabricator {1}{B}\nCreature — Human Artificer\nFabricate 2\n1/2\n"))
  end

  it "writes a counters-or-Servos choice on enter" do
    expect(source).to include("FabricateChoice", "EnterTheBattlefield", "amount: 2", "2.times")
  end

  it "evals" do
    TOPLEVEL_BINDING.eval(source.gsub("Test Fabricator", "Test Fabricator X").gsub("TestFabricator", "TestFabricatorX"), "(fabricate spec)")
    expect(Magic::Cards::TestFabricatorX).to be < Magic::Cards::Creature
  end
end
