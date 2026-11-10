# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Effects::ManifestFromHandsThenDraw do
  include_context "two player game"

  let(:text) do
    "Parsed Manifest Hands {1}{U}\nInstant\n" \
      "Up to two target players each manifest two cards from their hands. For each card manifested this way, you draw a card.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedManifestHands)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    [p1, p2].each { |player| player.hand.cards.to_a.dup.each { player.hand.remove(_1) } }
  end

  def cast
    card = Card("Parsed Manifest Hands", owner: p1)
    p1.hand.add(card)
    p1.add_mana(blue: 2)
    p1.cast(card:) { |a| a.pay_mana(generic: { blue: 1 }, blue: 1) }
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "manifests two cards from the chosen player's hand and draws a card for each" do
    2.times { p2.hand.add(Card("Grizzly Bears", owner: p2)) }
    library_before = p1.library.cards.size
    cast

    game.resolve_choice!(targets: [p2])
    game.resolve_choice!(targets: p2.hand.cards.to_a)
    game.settle!

    expect(p2.creatures.size).to eq(2)
    expect(p2.hand.cards).to be_empty
    expect(p1.library.cards.size).to eq(library_before - 2)
  end

  it "lets the caster target themself" do
    2.times { p1.hand.add(Card("Grizzly Bears", owner: p1)) }
    cast

    game.resolve_choice!(targets: [p1])
    game.resolve_choice!(targets: p1.hand.cards.to_a)
    game.settle!

    expect(p1.creatures.size).to eq(2)
    expect(p1.hand.items.size).to eq(2)
  end

  it "manifests nothing when no players are chosen" do
    2.times { p2.hand.add(Card("Grizzly Bears", owner: p2)) }
    cast

    game.resolve_choice!(targets: [])

    expect(p2.creatures).to be_empty
  end
end
