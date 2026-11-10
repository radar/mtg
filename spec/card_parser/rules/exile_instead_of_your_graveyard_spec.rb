# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"If a card or token would be put into your graveyard from anywhere, exile it instead.\"" do
  include_context "two player game"

  let(:text) { "Parsed Rest {2}{B}\nEnchantment\nIf a card or token would be put into your graveyard from anywhere, exile it instead.\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedRest)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    ResolvePermanent("Parsed Rest", owner: p1)
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles your dying creature instead of graveyarding it" do
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    bears.destroy!
    game.settle!

    expect(p1.graveyard.cards.map(&:name)).not_to include("Grizzly Bears")
    expect(game.exile.cards.map(&:name)).to include("Grizzly Bears")
  end

  it "exiles your discarded card" do
    card = Card("Grizzly Bears", owner: p1).tap { p1.hand.add(_1) }
    p1.hand.discard(card)
    game.settle!

    expect(p1.graveyard.cards).not_to include(card)
  end

  it "leaves the opponent's graveyard alone" do
    bears = ResolvePermanent("Grizzly Bears", owner: p2)
    bears.destroy!
    game.settle!

    expect(p2.graveyard.cards.map(&:name)).to include("Grizzly Bears")
  end
end
