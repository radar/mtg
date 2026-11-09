# frozen_string_literal: true

require "spec_helper"

RSpec.describe "modified creature death triggers" do
  def source_for(line)
    Magic::CardGenerator.generate(Magic::CardParser.parse("Test Thing {2}\nCreature — Construct\n#{line}\n2/2\n"))
  end

  it "triggers when a modified creature you control dies" do
    expect(source_for("Whenever a modified creature you control dies, draw a card.")).to include("event.permanent.modified?")
  end

  it "excludes itself for 'another'" do
    source = source_for("Whenever another modified creature you control dies, draw a card.")
    expect(source).to include("event.permanent != actor && event.permanent.modified?")
  end
end
