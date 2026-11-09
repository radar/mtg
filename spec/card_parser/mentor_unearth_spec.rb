# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Mentor and Unearth" do
  def source_for(line)
    Magic::CardGenerator.generate(Magic::CardParser.parse("Test Gate {2}{R}\nCreature — Golem\n#{line}\n2/3\n"))
  end

  it "writes a Mentor attack trigger" do
    expect(source_for("Mentor")).to include("Events::CreatureAttacked", "MentorTrigger", "attacking")
  end

  it "writes an Unearth graveyard ability" do
    source = source_for("Unearth {R}")
    expect(source).to include("activate_from_graveyard_as_sorcery", "graveyard_abilities", "grant_haste!", 'costs "{R}"')
  end

  it "evals Unearth" do
    TOPLEVEL_BINDING.eval(source_for("Unearth {R}").gsub("Test Gate", "Test Unearther").gsub("TestGate", "TestUnearther"), "(unearth spec)")
    expect(Magic::Cards::TestUnearther).to be < Magic::Cards::Creature
  end
end
