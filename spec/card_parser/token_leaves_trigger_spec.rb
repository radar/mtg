# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser generated 'Whenever a token you control leaves the battlefield' trigger" do
  include CardParserHelpers

  it "generates a trigger on LeftTheBattlefield for your tokens" do
    text = "Test Drainer {2}{B}\nCreature — Eldrazi\nWhenever a token you control leaves the battlefield, each opponent loses 1 life and you gain 1 life.\n2/2\n"
    source = Magic::CardGenerator.generate(Magic::CardParser.parse(text))
    expect(source).to include("Events::LeftTheBattlefield")
    expect(source).to include("event.permanent.token?")
  end
end
