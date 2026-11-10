# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Put a +1/+1 counter on target creature you control, then each modified creature you control deals damage equal to its power to target creature you don't control." do
  include_context "two player game"

  let(:text) do
    "Parsed Slammer {2}{G}\nInstant\n" \
      "Put a +1/+1 counter on target creature you control, then each modified creature you control deals damage equal to its power to target creature you don't control.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedSlammer)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:bear) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:other) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:dragon) { ResolvePermanent("Shivan Dragon", owner: p2) }
  let(:card) { Card("Parsed Slammer", owner: p1).tap { p1.hand.add(_1) } }

  def slam
    p1.add_mana(green: 3)
    p1.cast(card:) do |action|
      action.pay_mana(green: 1, generic: { green: 2 })
      action.targeting(bear, dragon)
    end
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "adds the counter, then only modified creatures deal damage" do
    slam

    expect(bear.power).to eq(3)
    expect(dragon.damage).to eq(3)
  end

  it "deals nothing from unmodified creatures (the other Bears adds no damage)" do
    other
    slam

    expect(dragon.damage).to eq(3)
  end
end
