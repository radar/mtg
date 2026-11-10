# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'During your turn, ~ has first strike.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Spikeling {R}\nCreature — Goblin\nDuring your turn, ~ has first strike.\n2/1\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:spikeling) { ResolvePermanent("Parsed Spikeling", owner: p1) }

  it "has first strike only during its controller's turn" do
    game.tick!
    expect(spikeling).to be_first_strike

    game.next_turn
    game.tick!
    expect(spikeling).not_to be_first_strike
  end
end

RSpec.describe Magic::CardParser::Rules::ConditionalKeyword do
  include CardParserHelpers
  include_context "two player game"

  it "parses the line and ignores other lines" do
    rule = described_class.parse("~ has hexproof as long as it's untapped.")
    expect(rule.keyword).to eq("hexproof")
    expect(described_class.parse("~ has wibble as long as it's untapped.")).to be_nil
  end

  describe "in play" do
    let(:text) { "Parsed Veil Sprite {1}{U}\nCreature — Faerie\n~ has hexproof as long as it's untapped.\n2/2\n" }

    before do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
      load_card(text)
      go_to_main_phase!
    end

    let(:sprite) { ResolvePermanent("Parsed Veil Sprite", owner: p1) }

    it "has hexproof while untapped" do
      expect(sprite.keywords).to include(Magic::Cards::Keywords::HEXPROOF)
    end

    it "loses hexproof when tapped" do
      sprite.tap!
      game.tick!

      expect(sprite.keywords).not_to include(Magic::Cards::Keywords::HEXPROOF)
    end
  end
end
