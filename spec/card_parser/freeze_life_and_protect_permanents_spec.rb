# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Until end of turn, your life total can't change, and permanents you control gain hexproof and indestructible." do
  include_context "two player game"

  let(:text) do
    "Parsed Life Ward {W}\nInstant\nUntil end of turn, your life total can't change, and permanents you control gain hexproof and indestructible.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedLifeWard)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "freezes the life total and protects permanents" do
    bears = ResolvePermanent("Grizzly Bears")
    card = Card("Parsed Life Ward", owner: p1)
    p1.hand.add(card)
    p1.add_mana(white: 1)
    p1.cast(card: card) { |a| a.pay_mana(white: 1) }
    game.stack.resolve!
    game.settle!
    p1.lose_life(5)

    expect(p1.life).to eq(20)
    expect(bears.has_keyword?(Magic::Cards::Keywords::HEXPROOF)).to eq(true)
    expect(bears.has_keyword?(Magic::Cards::Keywords::INDESTRUCTIBLE)).to eq(true)
  end

  it "does not freeze the life total unless cast" do
    p1.lose_life(5)

    expect(p1.life).to eq(15)
  end
end
