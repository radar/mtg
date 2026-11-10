# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Each opponent sacrifices a creature or planeswalker with the greatest mana value among ...\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Culling {2}{B}\nSorcery\n" \
      "Each opponent sacrifices a creature or planeswalker with the greatest mana value among creatures and planeswalkers they control.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedCulling)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "only offers the opponent's highest mana value creatures" do
    ResolvePermanent("Grizzly Bears", owner: p2)
    angel = ResolvePermanent("Serra Angel", owner: p2)
    card = Card("Parsed Culling", owner: p1).tap { p1.hand.add(_1) }

    cast_and_resolve(card: card, player: p1)
    game.settle!

    choice = game.choices.first
    expect(choice.choices.to_a).to eq([angel])
    game.resolve_choice!(target: angel)
    game.settle!

    expect(p2.creatures.map(&:name)).to eq(["Grizzly Bears"])
  end
end
