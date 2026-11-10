# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Put a +1/+1 counter on each Cat you control.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Cat Pump {1}{W}\nSorcery\nPut a +1/+1 counter on each Cat you control.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedCatPump)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "adds a counter to each of your Cats only" do
    cat = ResolvePermanent("Savannah Lions", owner: p1)
    other = ResolvePermanent("Grizzly Bears", owner: p1)
    card = Card("Parsed Cat Pump", owner: p1).tap { p1.hand.add(_1) }

    p1.add_mana(white: 2)
    p1.cast(card:) { _1.pay_mana(generic: { white: 1 }, white: 1) }
    game.stack.resolve!
    game.settle!

    expect(cat.power).to eq(3)
    expect(other.power).to eq(2)
  end
end
