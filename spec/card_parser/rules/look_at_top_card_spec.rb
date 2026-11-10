# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Rules::LookAtTopCard do
  it "parses the line and generates nothing" do
    text = "Parsed Seer {1}{U}\nCreature — Human Wizard\nYou may look at the top card of your library any time.\n1/1\n"

    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    expect(described_class.parse("You may look at the top card of your library any time.")).not_to be_nil
    expect(described_class.parse("Look at the top card of your library.")).to be_nil
  end
end
