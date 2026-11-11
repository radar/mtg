# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Target creature you control gets +1/+0 until end of turn. It deals damage equal to its power to up to one target creature an opponent controls." do
  include_context "two player game"

  let(:text) do
    "Parsed Assertion {1}{R}\nInstant\n" \
      "Target creature you control gets +1/+0 until end of turn. It deals damage equal to its power to up to one target creature an opponent controls.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedAssertion)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:mine) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let(:card) { Card("Parsed Assertion", owner: p1) }

  def cast_targeting(*targets)
    p1.hand.add(card)
    p1.add_mana(red: 1, colorless: 1)
    p1.cast(card:) do |action|
      action.targeting(*targets)
      action.pay_mana(generic: { colorless: 1 }, red: 1)
    end
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "pumps first, then deals the pumped power without taking damage back" do
    theirs = ResolvePermanent("Grizzly Bears", owner: p2)
    cast_targeting(mine, theirs)

    expect(mine.power).to eq(3)
    expect(p2.graveyard.cards.map(&:name)).to include("Grizzly Bears")
    expect(mine.damage).to eq(0)
  end

  it "still pumps when no creature is chosen to damage" do
    cast_targeting(mine)

    expect(mine.power).to eq(3)
    expect(mine.damage).to eq(0)
  end
end
