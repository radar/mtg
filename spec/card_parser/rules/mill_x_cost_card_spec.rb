# frozen_string_literal: true

require "spec_helper"

RSpec.describe "When ~ enters, mill six cards. You may put a card with {X} in its mana cost from among them into your hand." do
  include_context "two player game"

  let(:text) do
    "Parsed X Miller {3}{U}\nCreature — Elf Shaman\nWhen ~ enters, mill six cards. You may put a card with {X} in its mana cost from among them into your hand.\n2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedXMiller)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    p1.library.add(Card("Grizzly Bears", owner: p1))
    p1.library.add(Card("Meltdown", owner: p1))
    ResolvePermanent("Parsed X Miller", owner: p1)
    game.settle!
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "only offers cards with {X} in their mana cost" do
    expect(game.choices.first.choices.map(&:name)).to eq(["Meltdown"])
  end

  it "puts the chosen card into hand" do
    meltdown = game.choices.first.choices.first
    game.resolve_choice!(target: meltdown)

    expect(p1.hand.cards).to include(meltdown)
    expect(p1.graveyard.cards.map(&:name)).to include("Grizzly Bears")
  end
end
