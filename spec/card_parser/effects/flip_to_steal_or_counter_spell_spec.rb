# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Effects::FlipToStealOrCounterSpell do
  include_context "two player game"

  let(:text) do
    "Parsed Invert Flip {U}{U}{R}\nInstant\n" \
      "Choose target spell, then flip a coin. If you win the flip, gain control of that spell and you may choose new " \
      "targets for it. If you lose the flip, counter that spell.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedInvertFlip)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase_for!(p2)
    p2.add_mana(green: 2)
    p2.cast(card: bears) { |a| a.pay_mana(generic: { green: 1 }, green: 1) }
    p1.add_mana(blue: 2, red: 1)
  end

  let(:flip) { Card("Parsed Invert Flip", owner: p1) }
  let(:bears) { Card("Grizzly Bears", owner: p2) }

  def flip!
    p1.cast(card: flip) { |a| a.pay_mana(blue: 2, red: 1); a.targeting(game.stack.spells.find { _1.card == bears }) }
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "counters the spell when the flip is lost" do
    allow(p1).to receive(:flip_coin!).and_return(false)
    flip!

    expect(p2.graveyard.cards).to include(bears)
    expect(p1.creatures).to be_empty
    expect(p2.creatures).to be_empty
  end

  it "gives the spell to the caster when the flip is won" do
    allow(p1).to receive(:flip_coin!).and_return(true)
    flip!
    game.stack.resolve!
    game.settle!

    expect(p1.creatures.map(&:name)).to eq(["Grizzly Bears"])
    expect(p2.creatures).to be_empty
  end
end
