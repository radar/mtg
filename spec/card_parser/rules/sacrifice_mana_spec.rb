# frozen_string_literal: true

require "spec_helper"

RSpec.describe "mana abilities with a sacrifice cost" do
  it "writes the extra cost and mana" do
    source = Magic::CardGenerator.generate(Magic::CardParser.parse("Test Tower\nLand\n{T}, Sacrifice a creature: Add {B}{B}.\n"))
    expect(source).to include('costs "{T}, Sacrifice a creature"', "add_mana(black: 2)")
    expect { eval(source, TOPLEVEL_BINDING) }.not_to raise_error
  end
end
