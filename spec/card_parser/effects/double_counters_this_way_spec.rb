# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Put a +1/+1 counter on target creature you control, then double the number of +1/+1 counters on each creature that had a +1/+1 counter put on it this way.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Fangs {1}{G}\nSorcery\n" \
      "Put a +1/+1 counter on target creature you control, then double the number of +1/+1 counters on each creature that had a +1/+1 counter put on it this way.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedFangs)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "puts one counter on the target then doubles it" do
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    other = ResolvePermanent("Serra Angel", owner: p1)
    card = Card("Parsed Fangs", owner: p1).tap { p1.hand.add(_1) }

    cast_and_resolve(card: card, player: p1, targeting: bears)

    expect(bears.counters.of_type(Magic::Counters::Plus1Plus1).count).to eq(2)
    expect(other.counters.of_type(Magic::Counters::Plus1Plus1).count).to eq(0)
  end
end
