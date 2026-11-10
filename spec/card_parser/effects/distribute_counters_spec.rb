# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Distribute two +1/+1 counters among one or two target creatures." do
  include_context "two player game"

  let(:text) { "Parsed Distribute {W}{B}\nSorcery\nDistribute two +1/+1 counters among one or two target creatures.\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedDistribute)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let(:card) { Card("Parsed Distribute", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:other) { ResolvePermanent("Grizzly Bears", owner: p2) }

  def cast(*targets)
    p1.hand.add(card)
    p1.add_mana(white: 1, black: 1)
    p1.cast(card:) do |action|
      action.targeting(*targets)
      action.pay_mana(white: 1, black: 1)
    end
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "puts both counters on a single target" do
    cast(bears)

    expect(bears.power).to eq(4)
    expect(bears.toughness).to eq(4)
  end

  it "puts one counter on each of two targets" do
    cast(bears, other)

    expect(bears.power).to eq(3)
    expect(other.power).to eq(3)
  end
end
