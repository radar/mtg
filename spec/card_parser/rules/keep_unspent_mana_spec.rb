# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"You don't lose unspent red mana as steps and phases end.\"" do
  include_context "two player game"

  let(:text) { "Parsed Mana Keeper {1}{R}\nCreature — Elemental\nYou don't lose unspent red mana as steps and phases end.\n1/1\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedManaKeeper)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "keeps red mana across the end of a turn" do
    ResolvePermanent("Parsed Mana Keeper", owner: p1)
    p1.add_mana(red: 2)
    current_turn.end!
    current_turn.cleanup!
    game.next_turn

    expect(p1.mana_pool[:red]).to eq(2)
  end
end
