# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "Parsed 'Whenever another creature you control enters while ~ has a -1/-1 counter on it'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Wary Guard {2}{W}\nCreature — Kithkin Soldier\n" \
      "Whenever another creature you control enters while ~ has a -1/-1 counter on it, remove a -1/-1 counter from ~.\n4/4\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    load_card("Parsed Plain Bear {1}\nCreature — Bear\n1/1\n")
    go_to_main_phase!
  end

  let(:guard) { ResolvePermanent("Parsed Wary Guard", owner: p1) }

  def minus_counters = guard.counters.of_type(Magic::Counters::Minus1Minus1).count

  it "removes a counter when another creature enters" do
    guard.add_counter(Magic::Counters::Minus1Minus1, amount: 2)
    ResolvePermanent("Parsed Plain Bear", owner: p1)
    game.settle!

    expect(minus_counters).to eq(1)
  end

  it "does nothing without a counter" do
    ResolvePermanent("Parsed Plain Bear", owner: p1)
    game.settle!

    expect(minus_counters).to eq(0)
  end

  it "ignores the opponent's creatures" do
    guard.add_counter(Magic::Counters::Minus1Minus1, amount: 2)
    ResolvePermanent("Parsed Plain Bear", owner: p2)
    game.settle!

    expect(minus_counters).to eq(2)
  end
end
