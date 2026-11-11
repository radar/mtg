# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "destroy each" do
  it "destroys matching permanents up to the spell's X" do
    source = Magic::CardGenerator.generate(
      Magic::CardParser.parse("Test Melt {X}{R}\nSorcery\nDestroy each artifact with mana value X or less.\n")
    )
    expect(source).to include('by_any_type("Artifact")', "mana_value <=", "destroy!")
    expect { eval(source, TOPLEVEL_BINDING) }.not_to raise_error
  end

  describe "Destroy all creatures. (Day of Judgment)" do
    include_context "two player game"
    include CardParserHelpers

    let(:text) { "Parsed Day Of Judgment {2}{W}{W}\nSorcery\nDestroy all creatures.\n" }
    let!(:card_class) { load_card(text) }
    let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }
    let!(:nighthawk) { ResolvePermanent("Vampire Nighthawk", owner: p2) }
    let!(:island) { ResolvePermanent("Island", owner: p2) }

    it "is supported" do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
    end

    it "destroys every creature and leaves other permanents" do
      go_to_main_phase!
      card = Card("Parsed Day Of Judgment", owner: p1)
      p1.hand.add(card)
      p1.add_mana(white: 4)
      p1.cast(card:) { _1.pay_mana(white: 2, generic: { white: 2 }) }
      game.stack.resolve!
      game.settle!

      expect(p1.graveyard.cards.map(&:name)).to include("Grizzly Bears")
      expect(p2.graveyard.cards.map(&:name)).to eq(["Vampire Nighthawk"])
      expect(p2.permanents.map(&:name)).to eq(["Island"])
    end
  end
end
