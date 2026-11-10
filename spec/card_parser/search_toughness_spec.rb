# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser generated 'search for a creature card with toughness N or less'" do
  include CardParserHelpers
  include_context "two player game"

  before do
    go_to_main_phase!
    load_card("Test Seeker {2}{G}\nCreature — Elf\nWhen ~ enters, you may search your library for a creature card with toughness 2 or less, reveal it, put it into your hand, then shuffle.\n2/2\n")
  end

  it "filters the library by toughness" do
    source = Magic::CardGenerator.generate(Magic::CardParser.parse("Test Seeker {2}{G}\nCreature — Elf\nWhen ~ enters, you may search your library for a creature card with toughness 2 or less, reveal it, put it into your hand, then shuffle.\n2/2\n"))
    expect(source).to include("base_toughness <= 2")
  end
end
