# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser generated 'Whenever you sacrifice a nontoken permanent' trigger" do
  include CardParserHelpers

  it "generates a trigger that ignores tokens" do
    text = "Test Sacrificer {2}{B}\nCreature — Eldrazi\nWhenever you sacrifice a nontoken permanent, you gain 1 life.\n2/2\n"
    source = Magic::CardGenerator.generate(Magic::CardParser.parse(text))
    expect(source).to include("!event.permanent.token?")
    expect(source).to include("Events::PermanentSacrificed")
  end
end
