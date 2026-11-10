# frozen_string_literal: true

require "spec_helper"

RSpec.describe "target multicolored permanent" do
  include_context "two player game"

  before do
    unless Magic::Cards.const_defined?(:ParsedMulticolorPurge)
      text = "Parsed Multicolor Purge {1}{R}\nInstant\nDestroy target multicolored permanent.\n"
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let!(:gold) { ResolvePermanent("Soulherder", owner: p2) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }
  let(:purge) { Card("Parsed Multicolor Purge", owner: p1) }

  it "destroys a multicolored permanent" do
    p1.hand.add(purge)
    p1.add_mana(red: 2)
    p1.cast(card: purge) do |action|
      action.pay_mana(red: 1, generic: { red: 1 })
      action.targeting(gold)
    end
    game.stack.resolve!
    game.settle!

    expect(p2.graveyard.cards.map(&:name)).to eq(["Soulherder"])
    expect(p2.creatures).to include(bears)
  end

  it "parses \"that's one or more colors\" as excluding colorless permanents" do
    source = Magic::CardGenerator.generate(Magic::CardParser.parse(
      "Parsed Hue Purge {1}{R}\nInstant\nExile target permanent that's one or more colors.\n"
    ))
    expect(source).to include("battlefield.permanents.reject(&:colorless?)")
  end

  it "cannot target a monocoloured permanent" do
    p1.hand.add(purge)
    p1.add_mana(red: 2)

    expect do
      p1.cast(card: purge) do |action|
        action.pay_mana(red: 1, generic: { red: 1 })
        action.targeting(bears)
      end
    end.to raise_error(StandardError)
  end
end
