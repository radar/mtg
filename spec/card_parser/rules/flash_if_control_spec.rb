# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Rules::FlashIfControl do
  include CardParserHelpers
  include_context "two player game"

  it "parses the line, and ignores unknown types and other lines" do
    expect(described_class.parse("You may cast ~ as though it had flash if you control a Faerie.")).to eq(described_class.new(type: "Faerie"))
    expect(described_class.parse("You may cast ~ as though it had flash if you control a Wibble.")).to be_nil
    expect(described_class.parse("You may cast ~ as though it had flash if you behold a Dragon as an additional cost to cast it.")).to be_nil
  end

  describe "in play" do
    let(:text) { "Parsed Flash Sprite {2}{U}\nCreature — Faerie\nYou may cast this spell as though it had flash if you control a Faerie.\n2/2\n" }

    before do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
      load_card(text)
      load_card("Parsed Plain Faerie {1}\nCreature — Faerie\n1/1\n")
      go_to_main_phase!
    end

    let(:sprite) { Card("Parsed Flash Sprite", owner: p1) }

    it "has flash while you control a Faerie" do
      ResolvePermanent("Parsed Plain Faerie", owner: p1)

      expect(sprite.flash?).to be(true)
    end

    it "has no flash without a Faerie, or if only the opponent controls one" do
      expect(sprite.flash?).to be(false)

      ResolvePermanent("Parsed Plain Faerie", owner: p2)
      expect(sprite.flash?).to be(false)
    end
  end
end
