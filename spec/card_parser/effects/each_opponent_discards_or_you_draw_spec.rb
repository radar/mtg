# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Each opponent discards a card. For each opponent who can't, you draw a card." do
  include_context "two player game"

  let(:text) do
    "Parsed Rat Thief {B}\nInstant\nEach opponent discards a card. For each opponent who can't, you draw a card.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedRatThief)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  def cast_thief
    card = Card("Parsed Rat Thief", owner: p1)
    p1.hand.add(card)
    p1.add_mana(black: 1)
    p1.cast(card:) { |a| a.pay_mana(black: 1) }
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "makes an opponent with cards discard, and you do not draw" do
    hand = p1.hand.count
    cast_thief
    game.resolve_choice!(card: p2.hand.first)

    expect(p2.hand.count).to eq(6)
    expect(p1.hand.count).to eq(hand)
  end

  it "draws you a card when the opponent has an empty hand" do
    p2.hand.cards.to_a.dup.each { p2.hand.remove(_1) }
    hand = p1.hand.count
    cast_thief

    expect(p1.hand.count).to eq(hand + 1)
  end
end
