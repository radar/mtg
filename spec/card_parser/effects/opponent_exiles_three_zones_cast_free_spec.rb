# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Effects::OpponentExilesThreeZonesCastFree do
  include_context "two player game"

  let(:text) do
    "Parsed Crab {5}{B}{B}\nCreature — Crab Demon\n" \
      "When ~ enters, target opponent exiles the top card of their library, a card at random from their graveyard, " \
      "and a card at random from their hand. You may cast a spell from among cards exiled this way without paying " \
      "its mana cost.\n5/5\n"
  end

  let(:top) { Card("Grizzly Bears", owner: p2) }
  let(:graveyard_card) { Card("Colossal Dreadmaw", owner: p2) }
  let(:hand_card) { Card("Grizzly Bears", owner: p2) }

  before do
    unless Magic::Cards.const_defined?(:ParsedCrab)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    p2.hand.cards.to_a.dup.each { p2.hand.remove(_1) }
    p2.library.add(top)
    p2.graveyard.add(graveyard_card)
    p2.hand.add(hand_card)
    ResolvePermanent("Parsed Crab", owner: p1)
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles the top of the library, a graveyard card and a hand card" do
    expect(game.exile.cards).to contain_exactly(top, graveyard_card, hand_card)
  end

  it "lets the controller cast one of them for free" do
    game.resolve_choice!(target: graveyard_card)
    game.stack.resolve!

    expect(p1.creatures.map(&:name)).to include("Colossal Dreadmaw")
    expect(game.exile.cards).to contain_exactly(top, hand_card)
  end

  it "lets the controller decline" do
    game.skip_choice!

    expect(game.exile.cards.size).to eq(3)
  end
end
