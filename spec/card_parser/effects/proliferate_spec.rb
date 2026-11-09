# frozen_string_literal: true

require "spec_helper"

RSpec.describe "proliferate" do
  it "parses a bare proliferate effect" do
    text = "Test Evangel {2}{G}\nCreature — Elf\nWhenever another nontoken creature you control enters, proliferate.\n2/2\n"
    expect(Magic::CardGenerator.generate(Magic::CardParser.parse(text))).to include("proliferate")
  end
end
