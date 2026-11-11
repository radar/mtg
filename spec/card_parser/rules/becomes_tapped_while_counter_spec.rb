# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'Whenever ~ becomes tapped while it has a -1/-1 counter on it, remove a -1/-1 counter from it.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Reejerey {1}\nCreature — Elemental\n" \
      "Whenever ~ becomes tapped while it has a -1/-1 counter on it, remove a -1/-1 counter from it.\n3/3\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  def minus_counters(permanent) = permanent.counters.of_type(Magic::Counters::Minus1Minus1).count

  it "removes a -1/-1 counter when tapped with one on it" do
    creature = ResolvePermanent("Parsed Reejerey", owner: p1)
    creature.add_counter(Magic::Counters::Minus1Minus1, amount: 2)
    creature.tap!
    game.settle!

    expect(minus_counters(creature)).to eq(1)
  end

  it "does nothing when tapped with no -1/-1 counter" do
    creature = ResolvePermanent("Parsed Reejerey", owner: p1)
    creature.tap!
    game.settle!

    expect(minus_counters(creature)).to eq(0)
    expect(creature.tapped?).to be(true)
  end
end
