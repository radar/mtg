# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Whenever a creature you control with one or more counters on it dies, exile that many cards from the top of your library." do
  include_context "two player game"

  let(:text) do
    "Parsed Counter Urchin {2}{B}\nCreature — Ouphe\n" \
      "Whenever a creature you control with one or more counters on it dies, exile that many cards from the top of your library. Until your next end step, you may play those cards.\n3/4\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedCounterUrchin)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let!(:urchin) { ResolvePermanent("Parsed Counter Urchin", owner: p1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles one card per counter, playable until your next end step" do
    creature = ResolvePermanent("Courser Of Kruphix", owner: p1)
    2.times { creature.add_counter(Magic::Counters::Minus1Minus1) }
    top = p1.library.first(3)
    creature.destroy!
    game.settle!

    expect(top.map { _1.zone.exile? }).to eq([true, true, false])
    expect(top.first(2)).to all(satisfy { |card| game.play_permissions.permits?(card, p1) })
  end

  it "ignores a creature without counters" do
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    top = p1.library.first
    bears.destroy!
    game.settle!

    expect(top.zone).to be_library
  end

  it "ignores an opponent's creature with counters" do
    bears = ResolvePermanent("Grizzly Bears", owner: p2)
    bears.add_counter(Magic::Counters::Minus1Minus1)
    top = p1.library.first
    bears.destroy!
    game.settle!

    expect(top.zone).to be_library
  end
end
