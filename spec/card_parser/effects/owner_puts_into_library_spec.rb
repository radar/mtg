# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Owner puts target permanent into their library" do
  include_context "two player game"

  let(:text) do
    "Parsed Inferior {1}{U}\nInstant\nThe owner of target nonland permanent puts it into their library second from the top or on the bottom.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedInferior)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let(:spell) { Card("Parsed Inferior", owner: p1).tap { p1.hand.add(_1) } }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "lets the owner choose second from the top" do
    stone = ResolvePermanent("Mind Stone", owner: p2)
    cast_and_resolve(card: spell, player: p1, targeting: stone)

    expect(game.choices.last.chooser).to eq(p2)
    game.resolve_choice!(position: :second)

    expect(game.battlefield.permanents).not_to include(stone)
    expect(p2.library.to_a[1]).to eq(stone.card)
  end

  it "lets the owner choose the bottom" do
    stone = ResolvePermanent("Mind Stone", owner: p2)
    cast_and_resolve(card: spell, player: p1, targeting: stone)
    game.resolve_choice!(position: :bottom)

    expect(p2.library.to_a.last).to eq(stone.card)
  end

  it "does not target lands" do
    forest = ResolvePermanent("Forest", owner: p2)
    expect(spell.target_choices).not_to include(forest)
  end
end
