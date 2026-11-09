# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Effects::Connive do
  it "parses 'It connives.'" do
    expect(described_class.parse("It connives.").resolve_call).to eq("connive")
  end

  it "parses a connive amount" do
    expect(described_class.parse("~ connives 2.").resolve_call).to eq("connive(amount: 2)")
  end

  it "generates an enters-or-attacks connive trigger pair" do
    text = "Test Rogue {1}{U}\nCreature — Human Rogue\nWhenever ~ enters or attacks, it connives.\n2/2\n"
    source = Magic::CardGenerator.generate(Magic::CardParser.parse(text))
    expect(source).to include("connive")
  end
end
