# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Rules::BeginsOnBattlefield do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Axe {4}\nArtifact — Equipment\nIf this card is in your opening hand, you may begin the game with it on the battlefield.\n" \
      "Equipped creature gets +1/+1 and has double strike and trample.\nEquip {3}\n"
  end

  # The card must exist before the shared context builds the libraries and starts the game.
  prepend_before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
  end

  def p1_library = [Card("Parsed Axe", owner: p1), *13.times.map { Card("Forest", owner: p1) }]

  let(:axe) { p1.hand.cards.find { _1.name == "Parsed Axe" } }

  it "offers to begin the game with it on the battlefield" do
    expect(game.choices.last).to be_a(Magic::Choice::BeginOnBattlefield)
    axe
    game.resolve_choice!

    expect(p1.permanents.map(&:name)).to eq(["Parsed Axe"])
  end

  it "stays in hand when declined" do
    axe
    game.skip_choice!

    expect(axe.zone).to be_hand
  end
end
