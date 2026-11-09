# frozen_string_literal: true

require "spec_helper"

RSpec.describe "return a creature you control to its owner's hand" do
  it "parses into return_own_permanent" do
    text = "Test Drake {U}\nCreature — Drake\nWhen ~ enters, return a creature you control to its owner's hand.\n1/1\n"
    expect(Magic::CardGenerator.generate(Magic::CardParser.parse(text))).to include('return_own_permanent("Creature")')
  end
end
