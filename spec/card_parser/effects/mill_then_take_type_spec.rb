# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'Target player mills five cards, then puts each Goblin card milled this way into their hand.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Grubbing {1}{B}\nSorcery\nTarget player mills five cards, then puts each Goblin card milled this way into their hand.\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  it "puts milled Goblins in hand and leaves other milled cards in the graveyard" do
    goblin = Card("Goblin Arsonist", owner: p2)
    p2.library.add(goblin)
    other = p2.library.cards[1]
    card = Card("Parsed Grubbing", owner: p1)
    p1.hand.add(card)
    p1.add_mana(black: 2)

    p1.cast(card:) { |a| a.pay_mana(generic: { black: 1 }, black: 1).targeting(p2) }
    game.stack.resolve!

    expect(p2.hand.cards).to include(goblin)
    expect(p2.graveyard.cards).to include(other)
    expect(p2.graveyard.cards).not_to include(goblin)
  end
end
