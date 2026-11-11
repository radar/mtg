# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "When ~ enters, if you cast it, return all non-Elemental creatures to their owners' hands." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Flock {1}
      Creature — Elemental
      When ~ enters, if you cast it, return all non-Elemental creatures to their owners' hands.
      2/2
    TEXT
  end
  let(:card) { Card("Parsed Flock", owner: p1) }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  it "returns non-Elementals when cast, sparing Elementals" do
    bears = ResolvePermanent("Grizzly Bears", owner: p2)
    p1.hand.add(card)
    p1.add_mana(colorless: 1)
    p1.cast(card:) { |a| a.pay_mana(generic: { colorless: 1 }) }
    game.stack.resolve!
    game.settle!

    expect(p2.hand.cards.map(&:name)).to include("Grizzly Bears")
    expect(bears.zone).not_to be_a(Magic::Zones::Battlefield)
    expect(p1.creatures.map(&:name)).to include("Parsed Flock")
  end

  it "does nothing when it did not enter from being cast" do
    bears = ResolvePermanent("Grizzly Bears", owner: p2)
    ResolvePermanent("Parsed Flock", owner: p1, cast: false)
    game.settle!

    expect(p2.creatures).to include(bears)
  end
end
