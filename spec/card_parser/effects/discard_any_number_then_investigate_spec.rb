# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Discard any number of cards, then investigate twice for each card discarded this way." do
  include_context "two player game"

  let(:text) do
    "Parsed Discard Saga {1}{U}\nEnchantment — Saga\nI — Draw a card.\n" \
      "II — Discard any number of cards, then investigate twice for each card discarded this way.\nIII — Draw a card.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedDiscardSaga)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    ResolvePermanent("Parsed Discard Saga", owner: p1)
    game.settle!
    2.times { game.next_turn }
    go_to_main_phase!
    game.stack.resolve!
    game.tick!
  end

  def clues = game.battlefield.controlled_by(p1).select { _1.name == "Clue" }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "discards the chosen cards and investigates twice for each" do
    discarded = p1.hand.cards.first(2)

    game.resolve_choice!(cards: discarded)
    game.settle!

    expect(p1.graveyard.cards).to include(*discarded)
    expect(clues.size).to eq(4)
  end

  it "makes no Clues when no cards are discarded" do
    game.resolve_choice!(cards: [])
    game.settle!

    expect(clues).to be_empty
  end
end
