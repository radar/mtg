# frozen_string_literal: true

require "spec_helper"

RSpec.describe "a legendary card named without a comma" do
  it "reads its first name as itself" do
    parser = Magic::CardParser.new("Imskir Iron-Eater {2}{R}\nLegendary Creature — Giant\nWhen Imskir enters, you gain 1 life.\n3/3\n")
    expect(parser.rules_lines).to eq(["When ~ enters, you gain 1 life."])
  end

  it "leaves a non-legendary card's first word alone" do
    parser = Magic::CardParser.new("Storm Crow {1}{U}\nCreature — Bird\nStorm\n1/2\n")
    expect(parser.rules_lines).to eq(["Storm"])
  end
end
