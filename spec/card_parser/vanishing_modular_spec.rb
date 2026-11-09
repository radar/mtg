# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Vanishing and Modular" do
  def source_for(types, line, stats)
    Magic::CardGenerator.generate(Magic::CardParser.parse("Test Thing {2}{U}\n#{types}\n#{line}\n#{stats}\n"))
  end

  it "writes a Vanishing upkeep trigger and time counters" do
    source = source_for("Creature — Whale", "Vanishing 2", "7/5")
    expect(source).to include('enters_with_counters "time", 2', "BeginningOfYourUpkeep", "Events::BeginningOfUpkeep")
  end

  it "writes a Modular death trigger and +1/+1 counters" do
    source = source_for("Artifact Creature — Bird", "Modular 3", "0/0")
    expect(source).to include('enters_with_counters "+1/+1", 3', "TriggeredAbility::Death", "MoveCounters")
  end

  it "evals" do
    TOPLEVEL_BINDING.eval(source_for("Creature — Whale", "Vanishing 2", "7/5").sub("TestThing", "TestVanisher").sub("Test Thing", "Test Vanisher"), "(vanishing spec)")
    expect(Magic::Cards::TestVanisher).to be < Magic::Cards::Creature
  end
end
