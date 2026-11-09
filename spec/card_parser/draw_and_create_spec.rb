# frozen_string_literal: true

require "spec_helper"

RSpec.describe "'<effect> and create ...' clauses" do
  it "splits 'Draw three cards and create a token' into two effects" do
    text = "Test Truths {3}{U}\nSorcery\nDraw three cards and create a 0/1 colorless Eldrazi Spawn creature token with \"Sacrifice this token: Add {C}.\"\n"
    source = Magic::CardGenerator.generate(Magic::CardParser.parse(text))
    expect(source).to include("draw!(3)").or include("draw")
    expect(source).to include("create_token")
  end
end
