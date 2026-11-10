# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Target creature you control gets +2/+2 until end of turn. It fights up to one target creature you don't control." do
  include_context "two player game"

  let(:text) do
    "Parsed Bridgeworks {1}{G}\nSorcery\n" \
      "Target creature you control gets +2/+2 until end of turn. It fights up to one target creature you don't control.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedBridgeworks)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:mine) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let(:card) { Card("Parsed Bridgeworks", owner: p1) }

  def cast_targeting(*targets)
    p1.hand.add(card)
    p1.add_mana(green: 1, colorless: 1)
    p1.cast(card:) do |action|
      action.targeting(*targets)
      action.pay_mana(generic: { colorless: 1 }, green: 1)
    end
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "pumps first, then fights, so the pumped power is dealt" do
    theirs = ResolvePermanent("Grizzly Bears", owner: p2)
    cast_targeting(mine, theirs)

    expect(mine.power).to eq(4)
    expect(p2.graveyard.cards.map(&:name)).to include("Grizzly Bears")
    expect(mine.damage).to eq(2)
  end

  it "still pumps when no creature is chosen to fight" do
    cast_targeting(mine)

    expect(mine.power).to eq(4)
    expect(mine.toughness).to eq(4)
    expect(mine.damage).to eq(0)
  end
end
