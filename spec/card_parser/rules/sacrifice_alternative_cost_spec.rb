# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Rules::SacrificeAlternativeCost do
  it "writes the sacrifice alternative cost" do
    text = "Test Flare {1}{U}{U}\nInstant\nYou may sacrifice a nontoken blue creature rather than pay ~'s mana cost.\nDraw a card.\n"
    source = Magic::CardGenerator.generate(Magic::CardParser.parse(text))
    expect(source).to include("def alternative_cost = Costs::SacrificeCreatureAlternativeCost.new(color: :blue)")
  end
end
