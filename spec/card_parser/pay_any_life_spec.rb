# frozen_string_literal: true

require "spec_helper"

RSpec.describe "At the beginning of your end step, you may pay any amount of life. If you do, draw that many cards." do
  include_context "two player game"

  let(:text) do
    "Parsed Life Drawer {2}{B}\nEnchantment\nAt the beginning of your end step, you may pay any amount of life. If you do, draw that many cards.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedLifeDrawer)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    ResolvePermanent("Parsed Life Drawer")
    current_turn.end!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "draws a card for each life paid" do
    hand = p1.hand.count
    game.resolve_choice!(amount: 3)
    game.settle!

    expect(p1.life).to eq(17)
    expect(p1.hand.count).to eq(hand + 3)
  end

  it "does nothing when declined" do
    hand = p1.hand.count
    game.skip_choice!
    game.settle!

    expect(p1.life).to eq(20)
    expect(p1.hand.count).to eq(hand)
  end
end
