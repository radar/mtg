# frozen_string_literal: true

require "spec_helper"

RSpec.describe "activated abilities with a spelled-out energy cost" do
  it "turns 'Pay six {E}' into six energy symbols" do
    text = "Test Cartographer {2}\nCreature — Construct\n{T}, Pay six {E}: Draw three cards.\n1/1\n"
    source = Magic::CardGenerator.generate(Magic::CardParser.parse(text))
    expect(source).to include("{E}{E}{E}{E}{E}{E}")
  end
end
