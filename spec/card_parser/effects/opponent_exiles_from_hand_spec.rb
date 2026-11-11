# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'Target opponent exiles two cards from their hand.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Intimidation {1}{B}\nSorcery\nTarget opponent exiles two cards from their hand.\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  def cast_intimidation
    card = Card("Parsed Intimidation", owner: p1)
    p1.hand.add(card)
    p1.add_mana(black: 2)
    p1.cast(card:) { |a| a.pay_mana(generic: { black: 1 }, black: 1).targeting(p2) }
    game.stack.resolve!
  end

  it "lets the opponent choose two cards from their hand to exile" do
    kept, *exiled = p2.hand.cards.first(3)

    cast_intimidation
    game.resolve_choice!(cards: exiled)

    expect(game.exile.cards).to include(*exiled)
    expect(p2.hand.cards).to include(kept)
    expect(p2.graveyard.cards).to be_empty
  end

  it "exiles only as many cards as the opponent holds" do
    p2.hand.cards.drop(1).each(&:move_to_graveyard!)
    only = p2.hand.cards.first

    cast_intimidation
    game.resolve_choice!(card: only)

    expect(game.exile.cards).to include(only)
    expect(p2.hand.cards).to be_empty
    expect(game.choices).to be_empty
  end

  it "asks nothing when the opponent has no cards in hand" do
    p2.hand.cards.dup.each(&:move_to_graveyard!)

    cast_intimidation

    expect(game.choices).to be_empty
  end
end
