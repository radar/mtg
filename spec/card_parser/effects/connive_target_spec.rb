# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Target creature you control connives X, where X is the number of creatures that died this turn\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Conniver {1}\nArtifact\n{T}: Target creature you control connives X, where X is the number of creatures that died this turn.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedConniver)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "connives X for the creatures that died this turn" do
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    doomed = ResolvePermanent("Grizzly Bears", owner: p2)
    conniver = ResolvePermanent("Parsed Conniver", owner: p1)
    doomed.destroy!
    game.settle!

    hand_before = p1.hand.count
    p1.activate_ability(ability: conniver.activated_abilities.first) { _1.targeting(bears) }
    game.stack.resolve!
    game.settle!
    # Connive X = 1: draws a card, then a discard choice is pending.
    expect(p1.hand.count).to eq(hand_before + 1)
    expect(game.choices).not_to be_empty
  end
end
