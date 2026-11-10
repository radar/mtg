# frozen_string_literal: true

require "spec_helper"

RSpec.describe "When ~ enters, you get {E}{E}. Then if you cast it from your hand, exile cards from the top of your library until you exile a nonland card. You may cast that card by paying an amount of {E} equal to its mana value rather than paying its mana cost." do
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Raptor {1}{R}
      Creature — Dinosaur
      When ~ enters, you get {E}{E}. Then if you cast it from your hand, exile cards from the top of your library until you exile a nonland card. You may cast that card by paying an amount of {E} equal to its mana value rather than paying its mana cost.
      2/1
    TEXT
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedRaptor)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let(:raptor) { Card("Parsed Raptor", owner: p1).tap { p1.hand.add(_1) } }

  # Puts the cards on top of p1's library, first one on top.
  def stack_library(*names)
    names.reverse.map { |name| Card(name, owner: p1).tap { p1.library.add(_1) } }.reverse
  end

  def cast_raptor!
    p1.add_mana(red: 2)
    p1.cast(card: raptor) { |a| a.pay_mana(generic: { red: 1 }, red: 1) }
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "gives two energy when it enters" do
    stack_library("Mountain")
    cast_raptor!

    expect(p1.energy).to eq(2)
  end

  it "exiles until a nonland card, then lets you pay its mana value in energy to cast it" do
    land, bears = stack_library("Mountain", "Grizzly Bears", "Island")
    cast_raptor!

    expect(land.zone).to be_exile
    expect(bears.zone).to be_exile
    expect(game.choices.first).to be_a(Magic::Choice::PayEnergy)
    game.resolve_choice!
    game.stack.resolve!
    game.settle!

    expect(p1.energy).to eq(0)
    expect(bears.zone).to be_battlefield
  end

  it "leaves the card exiled when you decline" do
    _, bears = stack_library("Mountain", "Grizzly Bears")
    cast_raptor!
    game.skip_choice!
    game.settle!

    expect(p1.energy).to eq(2)
    expect(bears.zone).to be_exile
  end

  it "offers nothing when the mana value is more than your energy" do
    _, angel = stack_library("Mountain", "Serra Angel")
    cast_raptor!

    expect(game.choices).to be_empty
    expect(angel.zone).to be_exile
  end

  it "casts a targeted spell at a chosen target" do
    stack_library("Lightning Bolt")
    enemy = ResolvePermanent("Grizzly Bears", owner: p2)
    ResolvePermanent("Serra Angel", owner: p2)
    cast_raptor!
    game.resolve_choice!
    game.resolve_choice!(target: enemy)
    game.stack.resolve!
    game.settle!

    expect(p1.energy).to eq(1)
    expect(p2.graveyard.cards.map(&:name)).to include("Grizzly Bears")
  end

  it "gives energy but exiles nothing when not cast from your hand" do
    top, = stack_library("Grizzly Bears")
    ResolvePermanent("Parsed Raptor", owner: p1)

    expect(p1.energy).to eq(2)
    expect(top.zone).to be_library
    expect(game.choices).to be_empty
  end
end
