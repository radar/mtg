# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Target creature you control gets +X/+X until end of turn. Then it fights up to one target creature you don't control." do
  include_context "two player game"

  let(:text) do
    "Parsed Primal Might {X}{G}\nSorcery\n" \
      "Target creature you control gets +X/+X until end of turn. Then it fights up to one target creature you don't control.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedPrimalMight)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:mine) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let(:card) { Card("Parsed Primal Might", owner: p1) }

  def cast_targeting(*targets, x:)
    p1.hand.add(card)
    p1.add_mana(green: 1 + x)
    p1.cast(card:, value_for_x: x) do |action|
      action.targeting(*targets)
      action.pay_mana(green: 1, x: { green: x })
    end
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "pumps by X, then fights with the pumped power" do
    theirs = ResolvePermanent("Serra Angel", owner: p2)
    cast_targeting(mine, theirs, x: 2)

    expect(p2.graveyard.cards.map(&:name)).to include("Serra Angel")
    expect(p1.graveyard.cards.map(&:name)).to include("Grizzly Bears")
  end

  it "pumps by X without a creature to fight" do
    cast_targeting(mine, x: 3)

    expect(mine.power).to eq(5)
    expect(mine.toughness).to eq(5)
    expect(mine.damage).to eq(0)
  end

  it "with X = 0 the fight uses the creature's own power" do
    theirs = ResolvePermanent("Grizzly Bears", owner: p2)
    cast_targeting(mine, theirs, x: 0)

    expect(mine.power).to eq(2)
    expect(p1.graveyard.cards.map(&:name)).to include("Grizzly Bears")
    expect(p2.graveyard.cards.map(&:name)).to include("Grizzly Bears")
  end
end
