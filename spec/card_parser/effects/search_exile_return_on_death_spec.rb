# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Search your library for an artifact card, exile it, then shuffle / put the exiled card into its owner's hand" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Hoarding Dragon {3}{R}{R}\nCreature — Dragon\nFlying\n" \
      "When this creature enters, you may search your library for an artifact card, exile it, then shuffle.\n" \
      "When this creature dies, you may put the exiled card into its owner's hand.\n4/4\n"
  end

  before { load_card(text) }

  let(:sword) { Card("Short Sword", owner: p1) }

  before { p1.library.add(sword) }

  let!(:dragon) { ResolvePermanent("Parsed Hoarding Dragon", owner: p1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  context "when the search is accepted" do
    before do
      game.resolve_choice!
      expect(game.choices.last.choices).to eq([sword])
      game.resolve_choice!(targets: [sword])
    end

    it "exiles the artifact" do
      expect(sword.zone).to be_exile
    end

    it "puts the exiled card into its owner's hand when it dies and you accept" do
      dragon.destroy!
      game.settle!
      game.resolve_choice!
      expect(sword.zone).to be_hand
    end

    it "leaves the card in exile when you decline" do
      dragon.destroy!
      game.settle!
      game.skip_choice!
      expect(sword.zone).to be_exile
    end
  end

  it "exiles nothing when the search is declined" do
    game.skip_choice!
    expect(sword.zone).to be_library
  end
end
