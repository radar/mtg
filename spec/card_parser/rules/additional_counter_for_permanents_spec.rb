# frozen_string_literal: true

require "spec_helper"

RSpec.describe %(Permanents you control have "Whenever one or more +1/+1 counters are put on this permanent, put an additional +1/+1 counter on it. This ability triggers only once each turn.") do
  include_context "two player game"

  let(:text) do
    "Parsed Wombat {B}{G}\nCreature — Wombat\n" \
      "Permanents you control have \"Whenever one or more +1/+1 counters are put on this permanent, put an additional +1/+1 counter on it. This ability triggers only once each turn.\"\n" \
      "2/3\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedWombat)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:wombat) { ResolvePermanent("Parsed Wombat", owner: p1) }

  def plus_counters(permanent) = permanent.counters.of_type(Magic::Counters::Plus1Plus1).count

  def put_counter(permanent)
    permanent.add_counter("+1/+1", amount: 1)
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "adds an additional counter to another permanent you control" do
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    put_counter(bears)

    expect(plus_counters(bears)).to eq(2)
  end

  it "triggers only once each turn for a permanent" do
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    put_counter(bears)
    put_counter(bears)

    expect(plus_counters(bears)).to eq(3)
  end

  it "ignores a permanent an opponent controls" do
    theirs = ResolvePermanent("Grizzly Bears", owner: p2)
    put_counter(theirs)

    expect(plus_counters(theirs)).to eq(1)
  end
end
