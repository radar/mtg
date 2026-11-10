# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Shuffle up to three target cards from your graveyard into your library." do
  include_context "two player game"

  let(:text) { "Parsed Shuffle {1}{U}\nSorcery\nShuffle up to three target cards from your graveyard into your library.\n" }
  let(:saga_text) do
    "Parsed Shuffle Saga {1}{U}\nEnchantment — Saga\nI — Draw a card.\nII — Draw a card.\n" \
      "III — Shuffle up to three target cards from your graveyard into your library.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedShuffle)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let(:card) { Card("Parsed Shuffle", owner: p1) }
  let(:in_graveyard) { 4.times.map { Card("Island", owner: p1) } }

  it "is supported, including as a saga chapter" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    expect(Magic::CardParser::Coverage.check(saga_text)).to be_supported
  end

  it "moves the chosen cards from the graveyard to the library" do
    in_graveyard.each { p1.graveyard.add(_1) }
    chosen = in_graveyard.first(3)
    library_before = p1.library.cards.size

    p1.hand.add(card)
    p1.add_mana(blue: 1, colorless: 1)
    p1.cast(card:) do |action|
      action.targeting(*chosen)
      action.pay_mana(generic: { colorless: 1 }, blue: 1)
    end
    game.stack.resolve!
    game.settle!

    expect(p1.library.cards.size).to eq(library_before + 3)
    expect(p1.graveyard.cards).to include(in_graveyard.last)
    expect(p1.graveyard.cards).not_to include(*chosen)
  end
end
