# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Target with a power filter after the controller" do
  include_context "two player game"

  let(:text) do
    "Parsed Big Exile {1}{W}\nSorcery\nExile target creature an opponent controls with power 3 or greater.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedBigExile)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let(:spell) { Card("Parsed Big Exile", owner: p1).tap { p1.hand.add(_1) } }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "only targets opposing creatures with power 3 or greater" do
    big = ResolvePermanent("Serra Angel", owner: p2)
    small = ResolvePermanent("Grizzly Bears", owner: p2)
    mine = ResolvePermanent("Serra Angel", owner: p1)

    expect(spell.target_choices).to contain_exactly(big)
    expect(spell.target_choices).not_to include(small, mine)
  end

  it "exiles the target" do
    big = ResolvePermanent("Serra Angel", owner: p2)
    cast_and_resolve(card: spell, player: p1, targeting: big)

    expect(game.exile.cards.map(&:name)).to include("Serra Angel")
  end
end
