# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Draw two cards. Then discard a card at random unless you pay {E}{E}.\"" do
  include_context "two player game"

  let(:text) { "Parsed Inspiration {1}{U}\nInstant\nDraw two cards. Then discard a card at random unless you pay {E}{E}.\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedInspiration)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  def resolve_spell
    card = Card("Parsed Inspiration", owner: p1).tap { p1.hand.add(_1) }
    cast_and_resolve(card: card, player: p1)
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "discards at once with too little energy" do
    hand = p1.hand.cards.size
    resolve_spell

    expect(game.choices).to be_empty
    expect(p1.hand.cards.size).to eq(hand + 2 - 1)
    expect(p1.graveyard.cards.size).to eq(2)
  end

  context "with energy" do
    before { p1.add_counter("energy", amount: 2) }

    it "keeps the hand when paying" do
      hand = p1.hand.cards.size
      resolve_spell
      game.resolve_choice!
      game.settle!

      expect(p1.energy).to eq(0)
      expect(p1.hand.cards.size).to eq(hand + 2)
    end

    it "discards when declining" do
      hand = p1.hand.cards.size
      resolve_spell
      game.skip_choice!
      game.settle!

      expect(p1.energy).to eq(2)
      expect(p1.hand.cards.size).to eq(hand + 2 - 1)
    end
  end
end
