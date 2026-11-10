# frozen_string_literal: true

require "spec_helper"

RSpec.describe "You may exile your hand. If you do, draw three cards." do
  include_context "two player game"

  let(:text) { "Parsed Hand Burner {1}{R}\nInstant\nYou may exile your hand. If you do, draw three cards.\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedHandBurner)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  def cast_burner
    card = Card("Parsed Hand Burner", owner: p1)
    p1.hand.add(card)
    p1.add_mana(red: 2)
    p1.cast(card:) { |a| a.pay_mana(red: 1, generic: { red: 1 }) }
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles the hand and draws three when accepted" do
    old_hand = p1.hand.cards.to_a.dup
    cast_burner
    game.resolve_choice!

    expect(p1.hand.count).to eq(3)
    expect(p1.hand.cards & old_hand).to be_empty
    expect(game.exile.cards).to include(*old_hand)
  end

  it "keeps the hand and draws nothing when declined" do
    cast_burner
    count = p1.hand.count
    game.skip_choice!

    expect(p1.hand.count).to eq(count)
  end
end
