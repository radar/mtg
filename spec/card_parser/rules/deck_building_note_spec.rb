# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Rules::DeckBuildingNote do
  [
    "A deck can have any number of cards named ~.",
    "~ can be your commander.",
    "Choose a Background",
    "Doctor's companion",
    "Friends forever",
    "Partner—Survivors",
    "Companion — Each creature card in your starting deck has a different creature type."
  ].each do |line|
    it "recognises #{line.inspect}" do
      expect(described_class.parse(line)).not_to be_nil
    end
  end

  it "ignores other lines" do
    expect(described_class.parse("Partner with Proud Mentor")).to be_nil
  end

  it "counts a commander note as fully parseable" do
    text = "Parsed Leader {1}{W}\nLegendary Creature — Human\nFlying\n~ can be your commander.\n2/2\n"
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end
end
