# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser generated 'Return an Elf you control to its owner's hand' cost" do
  include CardParserHelpers
  include_context "two player game"

  it "generates an activated ability with the return cost" do
    text = "Test Symbiote {1}{G}\nCreature — Elf\nReturn an Elf you control to its owner's hand: Untap target creature. Activate only once each turn.\n1/1\n"
    source = Magic::CardGenerator.generate(Magic::CardParser.parse(text))
    expect(source).to include("Return an Elf you control to its owner's hand")
    expect(source).to include("once_each_turn")
  end
end
