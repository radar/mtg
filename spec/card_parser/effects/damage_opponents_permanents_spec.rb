# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"~ deals 2 damage to each creature and planeswalker your opponents control\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Sweeper {2}{R}\nSorcery\n~ deals 2 damage to each creature and planeswalker your opponents control.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedSweeper)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "hits only opponents' creatures and planeswalkers" do
    mine = ResolvePermanent("Serra Angel", owner: p1)
    theirs = ResolvePermanent("Serra Angel", owner: p2)
    bears = ResolvePermanent("Grizzly Bears", owner: p2)

    p1.add_mana(red: 3)
    p1.cast(card: Card("Parsed Sweeper", owner: p1).tap { p1.hand.add(_1) }) { _1.pay_mana(generic: { red: 2 }, red: 1) }
    game.stack.resolve!
    game.settle!

    expect(bears.zone).to be_nil
    expect(theirs.damage).to eq(2)
    expect(mine.damage).to eq(0)
  end
end
