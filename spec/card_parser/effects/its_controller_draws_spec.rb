# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Exile target nonland permanent. Its controller draws two cards.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Dais Spell {2}{W}\nSorcery\nExile target nonland permanent. Its controller draws two cards.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedDaisSpell)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles the permanent and its controller (not the caster) draws two cards" do
    bears = ResolvePermanent("Grizzly Bears", owner: p2)
    card = Card("Parsed Dais Spell", owner: p1).tap { p1.hand.add(_1) }
    hand_before = [p1.hand.count, p2.hand.count]

    cast_and_resolve(card: card, player: p1, targeting: bears)

    expect(game.exile.cards.map(&:name)).to include("Grizzly Bears")
    expect(p2.hand.count).to eq(hand_before[1] + 2)
    expect(p1.hand.count).to eq(hand_before[0] - 1)
  end
end
