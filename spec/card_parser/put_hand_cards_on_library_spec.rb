# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser 'put N cards from your hand on top of your library in any order'" do
  include CardParserHelpers
  include_context "two player game"

  before do
    go_to_main_phase!
    load_card("Test Surge {U}\nInstant\nDraw two cards, then put two cards from your hand on top of your library in any order.\n")
  end

  let(:surge) { Card("Test Surge", owner: p1) }

  def cast_surge
    p1.hand.add(surge)
    p1.add_mana(blue: 1)
    p1.cast(card: surge) { _1.auto_pay_mana }
    game.stack.resolve!
  end

  it "puts the chosen cards back on top in the chosen order" do
    cast_surge
    first, second = p1.hand.cards.first(2)
    game.resolve_choice!(targets: [first, second])

    expect(p1.library.cards.first(2)).to eq([first, second])
    expect(p1.hand.cards).not_to include(first, second)
  end

  it "puts the first cards back when the choice is skipped" do
    cast_surge
    expected = p1.hand.cards.first(2)
    game.skip_choice!

    expect(p1.library.cards.first(2)).to eq(expected)
  end
end
