# frozen_string_literal: true

require "spec_helper"

RSpec.describe "sacrifice all" do
  it "sacrifices every matching permanent you control" do
    source = Magic::CardGenerator.generate(
      Magic::CardParser.parse("Test Titan {7}\nCreature — Eldrazi\nWhen ~ leaves the battlefield, sacrifice all creatures you control.\n7/7\n")
    )
    expect(source).to include('by_any_type("Creature")', "sacrifice!")
    expect { eval(source, TOPLEVEL_BINDING) }.not_to raise_error
  end
end
