# frozen_string_literal: true

require "spec_helper"

RSpec.describe "destroy each" do
  it "destroys matching permanents up to the spell's X" do
    source = Magic::CardGenerator.generate(
      Magic::CardParser.parse("Test Melt {X}{R}\nSorcery\nDestroy each artifact with mana value X or less.\n")
    )
    expect(source).to include('by_any_type("Artifact")', "mana_value <=", "destroy!")
    expect { eval(source, TOPLEVEL_BINDING) }.not_to raise_error
  end
end
