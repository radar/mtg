# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Rules::SpellsCantBeCountered do
  include CardParserHelpers
  include_context "two player game"

  it "parses the line and ignores the self-only one" do
    expect(described_class.parse("Spells you control can't be countered.")).to eq(described_class.new)
    expect(described_class.parse("~ can't be countered.")).to be_nil
  end

  describe "in play" do
    let(:text) { "Parsed Shield Goblin {1}{R}\nCreature — Goblin\nSpells you control can't be countered.\n2/2\n" }

    before do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
      load_card(text)
      go_to_main_phase!
    end

    it "stops its controller's spells being countered" do
      ResolvePermanent("Parsed Shield Goblin", owner: p1)

      expect(Card("Grizzly Bears", owner: p1).can_be_countered?).to be(false)
    end

    it "leaves the opponent's spells counterable" do
      ResolvePermanent("Parsed Shield Goblin", owner: p1)

      expect(Card("Grizzly Bears", owner: p2).can_be_countered?).to be(true)
    end

    it "does nothing once it leaves the battlefield" do
      goblin = ResolvePermanent("Parsed Shield Goblin", owner: p1)
      goblin.destroy!
      game.settle!

      expect(Card("Grizzly Bears", owner: p1).can_be_countered?).to be(true)
    end
  end

  describe "instant and sorcery spells only (Sphinx of the Final Word)" do
    let(:text) do
      "Parsed Final Sphinx {5}{U}{U}\nCreature — Sphinx\nThis spell can't be countered.\nFlying\nHexproof\n" \
        "Instant and sorcery spells you control can't be countered.\n5/5\n"
    end

    before do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
      load_card(text)
      go_to_main_phase!
    end

    it "protects its controller's instants and sorceries, not other spells or the opponent's, until it leaves" do
      sphinx = ResolvePermanent("Parsed Final Sphinx", owner: p1)

      expect(Card("Shock", owner: p1).can_be_countered?).to be(false)
      expect(Card("Duress", owner: p1).can_be_countered?).to be(false)
      expect(Card("Grizzly Bears", owner: p1).can_be_countered?).to be(true)
      expect(Card("Shock", owner: p2).can_be_countered?).to be(true)
      expect(Card("Parsed Final Sphinx", owner: p1).can_be_countered?).to be(false)

      sphinx.destroy!
      game.settle!

      expect(Card("Shock", owner: p1).can_be_countered?).to be(true)
    end
  end
end
