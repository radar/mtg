# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Gain control of all creatures target player controls.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Mind Thief {2}{U}\nSorcery\nGain control of all creatures target player controls.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedMindThief)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "takes every creature the target player controls and leaves the others" do
    theirs = ResolvePermanent("Grizzly Bears", owner: p2)
    mine = ResolvePermanent("Grizzly Bears", owner: p1)
    card = Card("Parsed Mind Thief", owner: p1).tap { p1.hand.add(_1) }

    cast_and_resolve(card: card, player: p1, targeting: p2)

    expect(theirs.controller).to eq(p1)
    expect(mine.controller).to eq(p1)
    expect(p2.creatures).to be_empty
  end
end
