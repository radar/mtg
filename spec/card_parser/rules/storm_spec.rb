# frozen_string_literal: true

require "spec_helper"

RSpec.describe "storm keyword" do
  include_context "two player game"

  let(:text) { "Parsed Storm Tonic {W}\nInstant\nStorm\nYou gain 1 life.\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedStormTonic)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  def cast_tonic
    p1.add_mana(white: 1)
    p1.cast(card: Card("Parsed Storm Tonic", owner: p1)) { |a| a.pay_mana(white: 1) }
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "makes no copies when it is the first spell cast this turn" do
    cast_tonic

    expect(p1.life).to eq(21)
  end

  it "makes a copy for each spell cast before it this turn" do
    2.times { cast_tonic }
    life_before = p1.life
    cast_tonic

    expect(p1.life - life_before).to eq(3)
  end
end
