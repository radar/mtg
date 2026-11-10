# frozen_string_literal: true

require "spec_helper"

RSpec.describe "As long as another player controls enchanted creature, it can't attack or block. Otherwise, ~ has umbra armor." do
  include_context "two player game"

  let(:text) do
    "Parsed Umbra {1}{W}\nEnchantment — Aura\nEnchant creature\n" \
      "As long as another player controls enchanted creature, it can't attack or block. Otherwise, ~ has umbra armor.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedUmbra)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:mine) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:theirs) { ResolvePermanent("Grizzly Bears", owner: p2) }

  def cast_umbra(target)
    p1.add_mana(white: 2)
    p1.cast(card: Card("Parsed Umbra", owner: p1)) { |a| a.pay_mana(generic: { white: 1 }, white: 1).targeting(target) }
    game.stack.resolve!
    game.settle!
    game.tick!
  end

  def umbra = game.battlefield.permanents.find { _1.name == "Parsed Umbra" }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "gives umbra armor on a creature its controller controls" do
    cast_umbra(mine)
    expect(mine.can_attack?).to eq(true)

    mine.destroy!
    game.settle!

    expect(mine.zone).to eq(game.battlefield)
    expect(umbra).to be_nil
  end

  it "stops a creature another player controls attacking or blocking" do
    cast_umbra(theirs)

    expect(theirs.can_attack?).to eq(false)
    expect(theirs.can_block?(mine)).to eq(false)
  end

  it "gives no umbra armor on a creature another player controls" do
    cast_umbra(theirs)
    theirs.destroy!
    game.settle!

    expect(p2.graveyard.cards.map(&:name)).to include("Grizzly Bears")
  end
end
