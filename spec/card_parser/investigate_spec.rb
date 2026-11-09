# frozen_string_literal: true

require "spec_helper"

RSpec.describe "investigate" do
  it "creates a Clue token" do
    source = Magic::CardGenerator.generate(
      Magic::CardParser.parse("Test Sleuth {1}{U}\nCreature — Human Detective\nWhenever ~ attacks, investigate.\n1/2\n")
    )
    expect(source).to include("create_token(token: Tokens::Clue)")
  end
end
