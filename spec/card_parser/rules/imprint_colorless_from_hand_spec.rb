# frozen_string_literal: true

require "spec_helper"

RSpec.describe "When ~ enters, you may exile a colorless card with mana value 7 or greater from your hand." do
  include_context "two player game"

  let(:text) { "Parsed Labyrinth\nLand\nWhen ~ enters, you may exile a colorless card with mana value 7 or greater from your hand.\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedLabyrinth)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let(:orrery) { Card("Chromatic Orrery", owner: p1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "offers no choice without a matching card" do
    p1.hand.add(Card("Blasphemous Act", owner: p1))
    p1.hand.add(Card("Sol Ring", owner: p1))
    ResolvePermanent("Parsed Labyrinth", owner: p1)
    game.settle!

    expect(game.choices).to be_empty
  end

  it "offers only a colorless card with mana value 7 or greater and exiles it with the land" do
    p1.hand.add(Card("Blasphemous Act", owner: p1))
    p1.hand.add(orrery)
    land = ResolvePermanent("Parsed Labyrinth", owner: p1)
    game.settle!

    expect(game.choices.last.choices).to contain_exactly(orrery)
    game.resolve_choice!(target: orrery)

    expect(land.exiled_cards).to include(orrery)
    expect(p1.hand.cards).not_to include(orrery)
  end
end
