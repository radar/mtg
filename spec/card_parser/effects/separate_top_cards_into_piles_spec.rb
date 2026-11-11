# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "When ~ enters, look at the top five cards of your library and separate them into a face-down pile and a face-up pile. ..." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Curator Of Destinies {4}{U}{U}\nCreature — Sphinx\nThis spell can't be countered.\nFlying\n" \
      "When this creature enters, look at the top five cards of your library and separate them into a face-down pile and a face-up pile. " \
      "An opponent chooses one of those piles. Put that pile into your hand and the other into your graveyard.\n5/5\n"
  end

  before { load_card(text) }

  let(:cards) { 5.times.map { Card("Grizzly Bears", owner: p1) } }

  before do
    cards.reverse_each { p1.library.add(_1) }
    ResolvePermanent("Parsed Curator Of Destinies", owner: p1)
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "puts the pile the opponent picks into your hand and the other into your graveyard" do
    expect(game.choices.last.choices).to eq(cards)
    game.resolve_choice!(face_down: cards.first(2))

    pick = game.choices.last
    expect(pick.chooser).to eq(p2)
    game.resolve_choice!(pile: :face_up)

    expect(cards.last(3).map(&:zone)).to all(be_hand)
    expect(cards.first(2).map(&:zone)).to all(be_graveyard)
  end

  it "allows an empty pile" do
    game.resolve_choice!(face_down: [])
    game.resolve_choice!(pile: :face_down)
    expect(cards.map(&:zone)).to all(be_graveyard)
  end
end
