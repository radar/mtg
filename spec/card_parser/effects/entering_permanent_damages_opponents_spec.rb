# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Effects::EnteringPermanentDamagesOpponents do
  include CardParserHelpers
  include_context "two player game"

  it "parses the line only" do
    expect(described_class.parse("It deals damage equal to its power to each opponent.")).to eq(described_class.new)
    expect(described_class.parse("It deals 2 damage to each opponent.")).to be_nil
  end

  describe "in play" do
    let(:text) do
      "Parsed Ember Chief {2}{R}\nCreature — Elemental\n" \
        "Whenever another Elemental you control enters, it deals damage equal to its power to each opponent.\n2/2\n"
    end

    before do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
      load_card(text)
      load_card("Parsed Big Elemental {3}\nCreature — Elemental\n4/4\n")
      load_card("Parsed Big Bear {3}\nCreature — Bear\n4/4\n")
      go_to_main_phase!
      ResolvePermanent("Parsed Ember Chief", owner: p1)
    end

    it "deals the entering Elemental's power to the opponent" do
      expect { ResolvePermanent("Parsed Big Elemental", owner: p1); game.settle! }.to change { p2.life }.by(-4)
    end

    it "ignores non-Elementals and the opponent's Elementals" do
      expect { ResolvePermanent("Parsed Big Bear", owner: p1); ResolvePermanent("Parsed Big Elemental", owner: p2); game.settle! }.not_to(change { p2.life })
    end
  end
end
